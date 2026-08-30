// 📌 目录位置：Sources/NovaCodableMacros/CodableMacro.swift
import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// ============================================================
// MARK: - 共享辅助
// ============================================================

/// 从宏属性节点解析 wiseInit 参数，默认 true
private func parseWiseInit(from node: AttributeSyntax) -> Bool {
    guard let args = node.arguments?.as(LabeledExprListSyntax.self),
          let expr = args.first(where: { $0.label?.text == "memberwiseInit" }) else {
        return true // 默认生成
    }
    return expr.expression.description.trimmingCharacters(in: .whitespaces) != "false"
}

private extension DeclGroupSyntax {
    /// 检查是否已明确声明 Codable 一致性
    var hasExplicitCodableConformance: Bool {
        var types: InheritedTypeListSyntax?
        if let d = self.as(StructDeclSyntax.self) { types = d.inheritanceClause?.inheritedTypes }
        else if let d = self.as(ClassDeclSyntax.self) { types = d.inheritanceClause?.inheritedTypes }
        guard let types else { return false }
        let names: Set<String> = ["Codable", "Swift.Codable", "Decodable", "Encodable"]
        return types.contains { names.contains($0.type.trimmedDescription) }
    }
}

// ============================================================
// MARK: - @Codable 宏（普通模型，无视继承）
// ============================================================

public struct CodableMacro: MemberMacro, ExtensionMacro {

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        // 🌟 1. 智能路由：如果是枚举，直接移交给专门的枚举宏处理
        if declaration.is(EnumDeclSyntax.self) {
            return try CodableEnumMacro.expansion(
                of: node,
                attachedTo: declaration,
                providingExtensionsOf: type,
                conformingTo: protocols,
                in: context
            )
        }
        
        if declaration.hasExplicitCodableConformance { return [] }
        let ext: DeclSyntax = "extension \(type.trimmed): Swift.Codable {}"
        return [ext.cast(ExtensionDeclSyntax.self)]
    }

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // 🌟 2. 智能路由：如果是枚举，直接移交给专门的枚举宏生成安全的 init 和 encode
        if declaration.is(EnumDeclSyntax.self) {
            return try CodableEnumMacro.expansion(
                of: node,
                providingMembersOf: declaration,
                in: context
            )
        }
        
        let isClass  = declaration.is(ClassDeclSyntax.self)
        let wiseInit = parseWiseInit(from: node)

        let container = try ModelMemberPropertyContainer(decl: declaration, context: context)
        var decls: [DeclSyntax] = []

        // 不生成 CodingKeys：decode/encode 走 NovaAnyKey + 属性名/@SerializedName
        decls.append(container.genDecoderInitializer(isClass: isClass, isOverride: false))
        decls.append(container.genEncodeFunction(isClass: isClass, isOverride: false))

        if wiseInit {
            decls.append(container.genMemberwiseInit(isClass: isClass, parentProperties: nil))
        }

        return decls
    }
}

// ============================================================
// MARK: - @CodableSubclass 宏（子类继承模型，必定生成 super）
// ============================================================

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

        // 不生成 CodingKeys：decode/encode 走 NovaAnyKey + 属性名/@SerializedName
        decls.append(container.genDecoderInitializer(isClass: true, isOverride: true))
        decls.append(container.genEncodeFunction(isClass: true, isOverride: true))

        if wiseInit {
            // 传入 [] 激活子类的 super.init() 生成
            decls.append(container.genMemberwiseInit(isClass: true, parentProperties: []))
        }

        return decls
    }
}
