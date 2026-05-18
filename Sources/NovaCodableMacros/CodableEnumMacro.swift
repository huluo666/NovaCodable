//
//  CodableEnumMacro.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/17.
//

import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SwiftDiagnostics

private struct EnumMacroDiagnostic: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity
}

public struct CodableEnumMacro: MemberMacro, ExtensionMacro {

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.is(EnumDeclSyntax.self) else { return [] }
        let ext: DeclSyntax = "extension \(type.trimmed): Swift.Codable {}"
        return [ext.cast(ExtensionDeclSyntax.self)]
    }

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {

        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else { return [] }

        var rawType = "String"
        if let inherited = enumDecl.inheritanceClause?.inheritedTypes.first?.type.trimmedDescription {
            rawType = inherited
        }

        var defaultCaseName: String? = nil
        for member in enumDecl.memberBlock.members {
            if let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) {
                let hasDefault = caseDecl.attributes.contains { attr in
                    attr.as(AttributeSyntax.self)?.attributeName.as(IdentifierTypeSyntax.self)?.description == "CodableDefault"
                }
                if hasDefault, let element = caseDecl.elements.first {
                    defaultCaseName = element.name.text
                    break
                }
            }
        }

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

        let accessModifier = enumDecl.modifiers.contains(where: { $0.name.text == "public" }) ? "public" : ""

        var smartCoercionCode = ""
        if rawType == "String" {
            smartCoercionCode = """
                    // 容错：后端误传 Int 时，转为 String
                    if let intValue = try? container.decode(Int.self), let val = Self(rawValue: String(intValue)) {
                        self = val
                        return
                    }
            """
        } else if rawType == "Int" {
            smartCoercionCode = """
                    // 容错：后端误传 String 时，转为 Int
                    if let strValue = try? container.decode(String.self), let val = Self(rawValue: Int(strValue) ?? 0) {
                        self = val
                        return
                    }
            """
        }

        let initDecl: DeclSyntax = """
        \(raw: accessModifier) init(from decoder: Decoder) throws {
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
        \(raw: accessModifier) func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(self.rawValue)
        }
        """

        return [initDecl, encodeDecl]
    }
}
