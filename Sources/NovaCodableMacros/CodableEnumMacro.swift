//
//  CodableEnumMacro.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/17.
//
// 📌 目录位置：Sources/NovaCodableMacros/CodableEnumMacro.swift
import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SwiftDiagnostics

// MARK: - 诊断消息结构
private struct EnumMacroDiagnostic: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity
}

public struct CodableEnumMacro: MemberMacro, ExtensionMacro {
    
    // MARK: - 1. 自动遵守 Codable
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else { return [] }
        
        // 防止开发者手动写了 Codable 导致重复继承警告
        if let inheritedTypes = enumDecl.inheritanceClause?.inheritedTypes {
            let explicitlyConforms = inheritedTypes.contains {
                let name = $0.type.trimmedDescription
                return name == "Codable" || name == "Swift.Codable" || name == "Decodable" || name == "Encodable"
            }
            if explicitlyConforms { return [] }
        }
        
        let ext: DeclSyntax = "extension \(type.trimmed): Swift.Codable {}"
        return [ext.cast(ExtensionDeclSyntax.self)]
    }
    
    // MARK: - 2. 生成高性能的 init 和 encode
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else { return [] }

        // 1. 精准提取枚举的 RawType
        var rawType: String? = nil
        let stringTypes: Set<String> = ["String", "Substring"]
        let intTypes: Set<String> = ["Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64"]
        let doubleTypes: Set<String> = ["Double", "Float", "CGFloat"]
        
        if let inheritedTypes = enumDecl.inheritanceClause?.inheritedTypes {
            for inherited in inheritedTypes {
                let typeName = inherited.type.trimmedDescription
                if stringTypes.contains(typeName) || intTypes.contains(typeName) || doubleTypes.contains(typeName) {
                    rawType = typeName
                    break
                }
            }
        }
        
        // 🚨 安全校验：如果没有找到基础类型，抛出错误（防止生成的 RawValue.self 无法编译）
        guard let safeRawType = rawType else {
            context.diagnose(.init(
                node: enumDecl,
                message: EnumMacroDiagnostic(
                    message: "NovaCodable: 枚举必须声明基础 RawType (例如 String 或 Int) 才能安全生成容错代码。",
                    diagnosticID: .init(domain: "NovaCodable", id: "MissingRawType"),
                    severity: .error
                )
            ))
            return []
        }

        // 2. 遍历寻找被 @CodableDefault 标记的 case
        var defaultCaseName: String? = nil
        for member in enumDecl.memberBlock.members {
            if let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) {
                // 🌟 修复点：使用 .trimmedDescription 剔除空格和注释干扰
                let hasDefault = caseDecl.attributes.contains { attr in
                    attr.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "CodableDefault"
                }
                if hasDefault, let element = caseDecl.elements.first {
                    defaultCaseName = element.name.text
                    break
                }
            }
        }

        // 🚨 严格校验：如果没有标记默认值，抛出编译错误
        guard let defaultName = defaultCaseName else {
            context.diagnose(.init(
                node: enumDecl,
                message: EnumMacroDiagnostic(
                    message: "NovaCodable: 安全枚举必须使用 @CodableDefault 标记一个 fallback case (例如：@CodableDefault case unknown)",
                    diagnosticID: .init(domain: "NovaCodable", id: "MissingCodableDefault"),
                    severity: .error
                )
            ))
            return []
        }

        let accessModifier = enumDecl.novaAccessKeyword
        let accessPrefix = accessModifier.isEmpty ? "" : "\(accessModifier) "

        // 3. 🌟 编译期生成多维度智能容错代码 (消除死代码) 🌟
        var smartCoercionCode = ""
        
        if stringTypes.contains(safeRawType) {
            smartCoercionCode = """
                    // 容错 1：后端误传 Int 时，转为 String
                    if let intValue = try? container.decode(Int.self), let val = Self(rawValue: String(intValue)) {
                        self = val
                        return
                    }
                    // 容错 2：后端误传 Double/Float 时，去除多余的小数点再转 String
                    if let doubleValue = try? container.decode(Double.self) {
                        let strVal = doubleValue.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(doubleValue)) : String(doubleValue)
                        if let val = Self(rawValue: strVal) {
                            self = val
                            return
                        }
                    }
            """
        } else if intTypes.contains(safeRawType) {
            smartCoercionCode = """
                    // 容错 1：后端误传 String 时，尝试转为 Int 或去除浮点字符串的小数点
                    if let strValue = try? container.decode(String.self) {
                        if let intVal = Int(strValue), let val = Self(rawValue: intVal) {
                            self = val
                            return
                        }
                        if let doubleVal = Double(strValue), let val = Self(rawValue: Int(doubleVal.rounded())) {
                            self = val
                            return
                        }
                    }
                    // 容错 2：后端 JSON 中传了浮点数 1.0 (其实是 1)
                    if let doubleValue = try? container.decode(Double.self), let val = Self(rawValue: Int(doubleValue.rounded())) {
                        self = val
                        return
                    }
            """
        } else if doubleTypes.contains(safeRawType) {
            smartCoercionCode = """
                    // 容错 1：后端误传 String 时，尝试转为 Double
                    if let strValue = try? container.decode(String.self), let doubleVal = Double(strValue), let val = Self(rawValue: doubleVal) {
                        self = val
                        return
                    }
                    // 容错 2：后端误传 Int 时，转为 Double
                    if let intValue = try? container.decode(Int.self), let val = Self(rawValue: Double(intValue)) {
                        self = val
                        return
                    }
            """
        }

        // 4. 组合生成最安全的 init 与最高效的 encode
        let initDecl: DeclSyntax = """
        \(raw: accessPrefix)init(from decoder: Decoder) throws {
            if let container = try? decoder.singleValueContainer() {
                // Fast Path: 正常类型解析
                if let rawValue = try? container.decode(RawValue.self), let val = Self(rawValue: rawValue) {
                    self = val
                    return
                }
        \(raw: smartCoercionCode)
            }
            // 兜底路径: 解析失败回退到默认值
            self = .\(raw: defaultName)
        }
        """

        let encodeDecl: DeclSyntax = """
        \(raw: accessPrefix)func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(self.rawValue)
        }
        """

        return [initDecl, encodeDecl]
    }
}
