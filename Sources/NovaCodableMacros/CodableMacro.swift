//
//  CodableMacro.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//
//

import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

private func parseWiseInit(from node: AttributeSyntax) -> Bool {
    guard let args = node.arguments?.as(LabeledExprListSyntax.self),
          let expr = args.first(where: { $0.label?.text == "memberwiseInit" }) else {
        return true 
    }
    return expr.expression.description.trimmingCharacters(in: .whitespaces) != "false"
}

private extension DeclGroupSyntax {

    var hasExplicitCodableConformance: Bool {
        var types: InheritedTypeListSyntax?
        if let d = self.as(StructDeclSyntax.self) { types = d.inheritanceClause?.inheritedTypes }
        else if let d = self.as(ClassDeclSyntax.self) { types = d.inheritanceClause?.inheritedTypes }
        guard let types else { return false }
        let names: Set<String> = ["Codable", "Swift.Codable", "Decodable", "Encodable"]
        return types.contains { names.contains($0.type.trimmedDescription) }
    }
}

public struct CodableMacro: MemberMacro, ExtensionMacro {

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        if declaration.hasExplicitCodableConformance { return [] }
        let ext: DeclSyntax = "extension \(type.trimmed): Swift.Codable {}"
        return [ext.cast(ExtensionDeclSyntax.self)]
    }

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        let isClass  = declaration.is(ClassDeclSyntax.self)
        let wiseInit = parseWiseInit(from: node)

        let container = try ModelMemberPropertyContainer(decl: declaration, context: context)
        var decls: [DeclSyntax] = []

        if let keys = container.genCodingKeys() { decls.append(keys) }

        decls.append(container.genDecoderInitializer(isClass: isClass, isOverride: false))
        decls.append(container.genEncodeFunction(isClass: isClass, isOverride: false))

        if wiseInit {
            decls.append(container.genMemberwiseInit(isClass: isClass, parentProperties: nil))
        }

        return decls
    }
}

public struct CodableSubclassMacro: MemberMacro {

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {

        guard declaration.is(ClassDeclSyntax.self) else { return [] }
        let wiseInit = parseWiseInit(from: node)

        let container = try ModelMemberPropertyContainer(decl: declaration, context: context)
        var decls: [DeclSyntax] = []

        if let keys = container.genCodingKeys() { decls.append(keys) }

        decls.append(container.genDecoderInitializer(isClass: true, isOverride: true))
        decls.append(container.genEncodeFunction(isClass: true, isOverride: true))

        if wiseInit {

            decls.append(container.genMemberwiseInit(isClass: true, parentProperties: []))
        }

        return decls
    }
}
