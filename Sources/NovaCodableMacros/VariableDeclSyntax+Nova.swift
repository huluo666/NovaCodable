//
//  VariableDeclSyntax+Nova.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//
// 📌 目录位置：Sources/NovaCodableMacros/VariableDeclSyntax+Nova.swift

import SwiftSyntax

// MARK: - 类型声明访问控制

private let novaAccessKeywords = ["open", "public", "package", "internal", "fileprivate", "private"]

extension DeclGroupSyntax {
    /// 类型级访问控制（只读 struct/class/enum 上的修饰符，忽略属性上的 private(set) 等）
    var novaAccessKeyword: String {
        for modifier in modifiers {
            let name = modifier.name.text
            if novaAccessKeywords.contains(name) { return name }
        }
        return ""
    }

    /// init(from:) / memberwise init 修饰符
    func novaInitModifier(isClass: Bool, isOverride: Bool = false) -> String {
        var parts: [String] = []
        if isOverride { parts.append("override") }
        if isClass { parts.append("required") }
        let access = novaAccessKeyword
        if !access.isEmpty { parts.append(access) }
        return parts.joined(separator: " ")
    }

    /// encode(to:) 等方法修饰符
    func novaMethodModifier(isOverride: Bool = false) -> String {
        var parts: [String] = []
        if isOverride { parts.append("override") }
        let access = novaAccessKeyword
        if !access.isEmpty { parts.append(access) }
        return parts.joined(separator: " ")
    }
}

// MARK: - TypeSyntax：Optional 识别与底层类型剥离（AST，非字符串替换）

extension TypeSyntax {
    /// 是否为可选类型：`T?` / `T!` / `Optional<T>` / `Swift.Optional<T>`
    var novaIsOptionalType: Bool {
        if self.is(OptionalTypeSyntax.self) { return true }
        if self.is(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return true }
        if let idType = self.as(IdentifierTypeSyntax.self), idType.name.text == "Optional" {
            return true
        }
        if let member = self.as(MemberTypeSyntax.self),
           member.name.text == "Optional",
           member.baseType.trimmedDescription == "Swift" {
            return true
        }
        return false
    }

    /// 去掉一层可选后的类型名，供 `decodeSmart*` 使用
    var novaDecodableBaseType: String {
        if let optional = self.as(OptionalTypeSyntax.self) {
            return optional.wrappedType.trimmedDescription
        }
        if let iuo = self.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return iuo.wrappedType.trimmedDescription
        }
        if let idType = self.as(IdentifierTypeSyntax.self),
           idType.name.text == "Optional",
           let wrapped = idType.genericArgumentClause?.arguments.first {
            return wrapped.argument.trimmedDescription
        }
        if let member = self.as(MemberTypeSyntax.self),
           member.name.text == "Optional",
           member.baseType.trimmedDescription == "Swift",
           let wrapped = member.genericArgumentClause?.arguments.first {
            return wrapped.argument.trimmedDescription
        }
        return trimmedDescription
    }
}

// MARK: - PatternBindingSyntax：按 binding 独立推断（修复同行多变量）

extension PatternBindingSyntax {
    var novaPropertyName: String? {
        pattern.as(IdentifierPatternSyntax.self)?.identifier.text
    }

    var novaInitializerExpr: String? {
        initializer?.value.trimmedDescription
    }

    /// `= nil` 不算有效 decode fallback（避免 `fallback: nil` 在非 Optional 泛参下编译失败）
    var novaHasNilLiteralInitializer: Bool {
        guard let value = initializer?.value else { return false }
        if value.is(NilLiteralExprSyntax.self) { return true }
        return value.trimmedDescription == "nil"
    }

    /// 标注类型，或从字面量初值推断（String / Int / Double / Bool）
    func novaInferType() -> String? {
        if let annotated = typeAnnotation?.type.trimmedDescription {
            return annotated
        }
        guard let initVal = initializer?.value else { return nil }
        if initVal.is(StringLiteralExprSyntax.self) { return "String" }
        if initVal.is(IntegerLiteralExprSyntax.self) { return "Int" }
        if initVal.is(FloatLiteralExprSyntax.self) { return "Double" }
        if initVal.is(BooleanLiteralExprSyntax.self) { return "Bool" }
        return nil
    }

    var novaHasUnsupportedCollectionLiteral: Bool {
        guard let initExpr = initializer?.value else { return false }
        return initExpr.is(ArrayExprSyntax.self) || initExpr.is(DictionaryExprSyntax.self)
    }

    var novaIsOptionalType: Bool {
        typeAnnotation?.type.novaIsOptionalType ?? false
    }

    /// decode 用的底层类型；无标注时用字面量推断结果
    func novaDecodableBaseType() -> String? {
        if let typeSyntax = typeAnnotation?.type {
            return typeSyntax.novaDecodableBaseType
        }
        return novaInferType()
    }
}

// MARK: - VariableDeclSyntax

extension VariableDeclSyntax {

    /// 是否是 let 绑定
    /// 用于区分 `let x: T = v`（固定常量）和 `var x: T = v`（带默认值的可变属性）
    var isLetBinding: Bool {
        bindingSpecifier.tokenKind == .keyword(.let)
    }

    /// 判断是否是存储属性（过滤掉 static 和 computed property）
    var isStoredProperty: Bool {
        if modifiers.contains(where: { $0.name.text == "static" }) { return false }
        guard let binding = bindings.last else { return false }

        switch binding.accessorBlock?.accessors {
        case .none:
            return true
        case let .accessors(accessors):
            for accessor in accessors {
                switch accessor.accessorSpecifier.tokenKind {
                case .keyword(.willSet), .keyword(.didSet): break // 属性观察器仍然是存储属性
                default: return false
                }
            }
            return true
        case .getter:
            return false
        }
    }

    /// 判断是否是 lazy 懒加载属性
    var isLazyVar: Bool {
        modifiers.contains(where: { $0.name.trimmedDescription == "lazy" })
    }
}
