//
//  ModelPropertyParser.swift
//  NovaCodable
//
// 📌 目录位置：Sources/NovaCodableMacros/ModelPropertyParser.swift
//
// 特性：
//   ① @SerializedName 多 Key 备选级联解析
//   ② let x: T = v 常量跳过 decode 赋值
//   ③ 按 binding 独立推断类型（同行多变量安全）
//   ④ AST 剥离 Optional / IUO，避免 Optional<T> 双重可选
//   ⑤ 可选属性带非 nil 默认值时走 fallback，保留开发者默认值
//   ⑥ 不生成死代码 CodingKeys（运行时用 NovaAnyKey）

import SwiftSyntax
import SwiftSyntaxMacros
import SwiftDiagnostics

// MARK: - 数据模型
struct ModelMemberProperty {
    var name: String
    /// 完整类型（含 `?` / `Optional<>`），用于 memberwise init 签名
    var type: String
    /// 剥掉一层可选后的类型，用于 decodeSmart* 泛型参数
    var decodableBaseType: String
    var isOptional: Bool = false

    /// 支持多个自定义 Key，用于版本兼容（如 @SerializedName("youtube_id", "yt_id")）
    var customKeys: [String] = []
    var initializerExpr: String?

    /// decode 跳过、memberwise init 不暴露，encode 正常发出
    var isLetConstant: Bool = false

    /// 编码时（App 发给后端）：永远只取第一个自定义 Key（主键）或变量名
    var encodeKey: String { customKeys.first ?? name }

    /// 解码时（接收后端数据）：返回所有的备选 Key 列表
    var decodeKeys: [String] { customKeys.isEmpty ? [name] : customKeys }

    /// 可用作 decode fallback 的默认值（排除 `nil`）
    var decodeFallbackExpr: String? {
        guard let expr = initializerExpr, expr != "nil" else { return nil }
        return expr
    }
}

// MARK: - 诊断消息（internal，便于跨文件和测试目标复用）
struct NovaDiagnosticMessage: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity
}

// MARK: - 属性容器
struct ModelMemberPropertyContainer {
    let context: MacroExpansionContext
    fileprivate let decl: DeclGroupSyntax
    fileprivate let memberProperties: [ModelMemberProperty]

    init(decl: DeclGroupSyntax, context: some MacroExpansionContext) throws {
        self.decl = decl
        self.context = context

        if decl.memberBlock.members.contains(where: { member in
            if let e = member.decl.as(EnumDeclSyntax.self) { return e.name.text == "CodingKeys" }
            if let t = member.decl.as(TypeAliasDeclSyntax.self) { return t.name.text == "CodingKeys" }
            return false
        }) {
            context.diagnose(.init(
                node: decl,
                message: NovaDiagnosticMessage(
                    message: "NovaCodable: 手写 CodingKeys 不会生效（解析走 NovaAnyKey + 属性名/@SerializedName）。请删除 CodingKeys，改用 @SerializedName(\"jsonKey\") 映射字段。",
                    diagnosticID: .init(domain: "NovaCodable", id: "manualCodingKeysIgnored"),
                    severity: .error
                )
            ))
        }

        self.memberProperties = try Self.fetchModelMemberProperties(decl: decl, context: context)
    }

    /// 是否直接继承 NSObject（需在 decode init 中先调用 super.init()）
    var inheritsFromNSObject: Bool {
        guard let classDecl = decl.as(ClassDeclSyntax.self),
              let inherited = classDecl.inheritanceClause?.inheritedTypes else { return false }
        return inherited.contains { Self.isNSObjectTypeName($0.type.trimmedDescription) }
    }

    private static func isNSObjectTypeName(_ name: String) -> Bool {
        name == "NSObject" || name.hasSuffix(".NSObject")
    }

    // MARK: - init(from: Decoder) 生成
    func genDecoderInitializer(isClass: Bool, isOverride: Bool = false) -> DeclSyntax {
        let body = memberProperties.compactMap { prop -> String? in
            // isLetConstant 属性跳过：值由声明处硬编码，JSON 不应覆盖
            guard !prop.isLetConstant else { return nil }

            let cleanType = prop.decodableBaseType
            let keys = prop.decodeKeys

            // 优先级：非 nil 默认值 fallback > 可选 IfPresent > 必填 decode
            // 字段缺失与 JSON null 均回落默认值（与非可选 fallback 语义一致）
            if keys.count == 1 {
                let strKey = "\"\(keys[0])\""
                if let defaultVal = prop.decodeFallbackExpr {
                    return "self.\(prop.name) = container.decodeSmart(\(cleanType).self, forStringKey: \(strKey), fallback: \(defaultVal))"
                } else if prop.isOptional {
                    return "self.\(prop.name) = try container.decodeSmartIfPresent(\(cleanType).self, forStringKey: \(strKey))"
                } else {
                    return "self.\(prop.name) = try container.decodeSmart(\(cleanType).self, forStringKey: \(strKey))"
                }
            } else {
                let keysLiteral = "[\(keys.map { "\"\($0)\"" }.joined(separator: ", "))]"
                if let defaultVal = prop.decodeFallbackExpr {
                    return "self.\(prop.name) = container.decodeSmart(\(cleanType).self, forStringKeys: \(keysLiteral), fallback: \(defaultVal))"
                } else if prop.isOptional {
                    return "self.\(prop.name) = try container.decodeSmartIfPresent(\(cleanType).self, forStringKeys: \(keysLiteral))"
                } else {
                    return "self.\(prop.name) = try container.decodeSmart(\(cleanType).self, forStringKeys: \(keysLiteral))"
                }
            }
        }.joined(separator: "\n        ")

        let modifier = decl.novaInitModifier(isClass: isClass, isOverride: isOverride)

        let superInitBlock: String
        if isOverride {
            superInitBlock = "        try super.init(from: decoder)\n"
        } else if isClass && inheritsFromNSObject {
            superInitBlock = "        super.init()\n"
        } else {
            superInitBlock = ""
        }

        return """
            \(raw: modifier) init(from decoder: Decoder) throws {
            \(raw: superInitBlock)        let container = try decoder.container(keyedBy: NovaAnyKey.self)
                \(raw: body)
            }
            """
    }

    // MARK: - encode(to: Encoder) 生成
    func genEncodeFunction(isClass: Bool, isOverride: Bool = false) -> DeclSyntax {
        let body = memberProperties.map { prop in
            let strKey = "\"\(prop.encodeKey)\""
            return prop.isOptional
                ? "try container.encodeIfPresent(self.\(prop.name), forStringKey: \(strKey))"
                : "try container.encode(self.\(prop.name), forStringKey: \(strKey))"
        }.joined(separator: "\n        ")

        let modifier = decl.novaMethodModifier(isOverride: isOverride)
        let superEncodeBlock = isOverride ? "        try super.encode(to: encoder)\n" : ""

        return """
            \(raw: modifier) func encode(to encoder: Encoder) throws {
            \(raw: superEncodeBlock)        var container = encoder.container(keyedBy: NovaAnyKey.self)
                \(raw: body)
            }
            """
    }

    // MARK: - Memberwise init 生成
    func genMemberwiseInit(isClass: Bool, parentProperties: [ModelMemberProperty]? = nil) -> DeclSyntax {
        let parentProps = parentProperties ?? []
        let allProps = parentProps + memberProperties

        let params = allProps
            .filter { !$0.isLetConstant }
            .map { prop in
                let defaultPart = prop.initializerExpr.map { " = \($0)" } ?? (prop.isOptional ? " = nil" : "")
                return "\(prop.name): \(prop.type)\(defaultPart)"
            }
            .joined(separator: ", ")

        let selfBody = memberProperties
            .filter { !$0.isLetConstant }
            .map { "self.\($0.name) = \($0.name)" }
            .joined(separator: "\n        ")

        let selfBodyStr = selfBody.isEmpty ? "" : "        \(selfBody)\n"

        let superCallLine: String
        if parentProperties != nil {
            let superArgs = parentProps
                .filter { !$0.isLetConstant }
                .map { "\($0.name): \($0.name)" }
                .joined(separator: ", ")
            superCallLine = superArgs.isEmpty ? "super.init()" : "super.init(\(superArgs))"
        } else {
            superCallLine = ""
        }

        let superBlock = superCallLine.isEmpty ? "" : "        \(superCallLine)\n"
        let initModifier = decl.novaMethodModifier(isOverride: false)

        return """
            \(raw: initModifier) init(\(raw: params)) {
            \(raw: selfBodyStr)\(raw: superBlock)            }
            """
    }
}

// MARK: - 私有：属性解析
private extension ModelMemberPropertyContainer {

    static func fetchModelMemberProperties(
        decl: DeclGroupSyntax,
        context: MacroExpansionContext
    ) throws -> [ModelMemberProperty] {
        var result: [ModelMemberProperty] = []

        for member in decl.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  variable.isStoredProperty,
                  !variable.isLazyVar
            else { continue }

            var isIgnored = false
            var customKeys: [String] = []

            for attr in variable.attributes {
                guard let attrName = attr.as(AttributeSyntax.self)?.attributeName.as(IdentifierTypeSyntax.self)?.description else { continue }

                if attrName == "CodableIgnore" {
                    isIgnored = true
                    break
                } else if attrName == "SerializedName" {
                    if let args = attr.as(AttributeSyntax.self)?.arguments?.as(LabeledExprListSyntax.self) {
                        customKeys = args.compactMap {
                            $0.expression.description.replacingOccurrences(of: "\"", with: "")
                        }
                    }
                }
            }

            guard !isIgnored else { continue }

            // 按具体 binding 遍历，避免同行多变量共用第一个类型/默认值
            for binding in variable.bindings {
                guard let name = binding.novaPropertyName else { continue }

                let initializerExpr = binding.novaInitializerExpr
                let isLetConstant = variable.isLetBinding && initializerExpr != nil

                guard let safeType = binding.novaInferType() else {
                    let hint = binding.novaHasUnsupportedCollectionLiteral
                        ? "集合/字典字面量无法自动推断元素类型，请显式标注（例如：var \(name): [String] = []）"
                        : "请显式标注类型（例如：var \(name): YourType）"
                    context.diagnose(.init(
                        node: variable,
                        message: NovaDiagnosticMessage(
                            message: "NovaCodable: 无法推断 '\(name)' 的类型，\(hint)",
                            diagnosticID: .init(domain: "NovaCodable", id: "inferTypeFailed"),
                            severity: .error
                        )
                    ))
                    continue
                }

                let baseType = binding.novaDecodableBaseType() ?? safeType

                result.append(ModelMemberProperty(
                    name: name,
                    type: safeType,
                    decodableBaseType: baseType,
                    isOptional: binding.novaIsOptionalType,
                    customKeys: customKeys,
                    initializerExpr: initializerExpr,
                    isLetConstant: isLetConstant
                ))
            }
        }

        return result
    }
}
