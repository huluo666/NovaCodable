//
//  VariableDeclSyntax+Nova.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//

import SwiftSyntax

extension VariableDeclSyntax {

    var isLetBinding: Bool {
        bindingSpecifier.tokenKind == .keyword(.let)
    }

    var isStoredProperty: Bool {
        if modifiers.contains(where: { $0.name.text == "static" }) { return false }
        guard let binding = bindings.last else { return false }

        switch binding.accessorBlock?.accessors {
        case .none:
            return true
        case let .accessors(accessors):
            for accessor in accessors {
                switch accessor.accessorSpecifier.tokenKind {
                case .keyword(.willSet), .keyword(.didSet): break 
                default: return false
                }
            }
            return true
        case .getter:
            return false
        }
    }

    var inferType: String? {
        var type: String? = bindings.compactMap(\.typeAnnotation).first?.type.trimmedDescription
        if type == nil, let initExpr = bindings.compactMap(\.initializer).first?.value {
            if initExpr.is(StringLiteralExprSyntax.self)  { type = "String" }
            else if initExpr.is(IntegerLiteralExprSyntax.self) { type = "Int" }
            else if initExpr.is(FloatLiteralExprSyntax.self)   { type = "Double" }
            else if initExpr.is(BooleanLiteralExprSyntax.self) { type = "Bool" }
        }
        return type
    }

    var isOptionalType: Bool {
        guard let typeSyntax = bindings.compactMap(\.typeAnnotation).first?.type else { return false }

        if typeSyntax.is(OptionalTypeSyntax.self) { return true }

        if let idType = typeSyntax.as(IdentifierTypeSyntax.self), idType.name.text == "Optional" {
            return true
        }
        return false
    }

    var isLazyVar: Bool {
        modifiers.contains(where: { $0.name.trimmedDescription == "lazy" })
    }
}
