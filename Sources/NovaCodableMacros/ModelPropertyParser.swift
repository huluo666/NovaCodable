//
//  ModelPropertyParser.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//
//

import SwiftSyntax
import SwiftSyntaxMacros
import SwiftDiagnostics

struct ModelMemberProperty {
    var name: String
    var type: String
    var isOptional: Bool = false

    var customKeys: [String] = []
    var initializerExpr: String?

    var isLetConstant: Bool = false

    var encodeKey: String { customKeys.first ?? name }

    var decodeKeys: [String] { customKeys.isEmpty ? [name] : customKeys }
}

struct NovaDiagnosticMessage: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity
}

struct ModelMemberPropertyContainer {
    let context: MacroExpansionContext
    fileprivate let decl: DeclGroupSyntax
    fileprivate let memberProperties: [ModelMemberProperty]  

    init(decl: DeclGroupSyntax, context: some MacroExpansionContext) throws {
        self.decl = decl
        self.context = context
        self.memberProperties = try Self.fetchModelMemberProperties(decl: decl, context: context)
    }

    var hasManualCodingKeys: Bool {
        decl.memberBlock.members.contains { member in
            if let e = member.decl.as(EnumDeclSyntax.self)      { return e.name.text == "CodingKeys" }
            if let t = member.decl.as(TypeAliasDeclSyntax.self) { return t.name.text == "CodingKeys" }
            return false
        }
    }

    func genCodingKeys() -> DeclSyntax? {
        guard !hasManualCodingKeys else { return nil }

        let cases = memberProperties.map { prop in
            prop.name != prop.encodeKey
                ? "case \(prop.name) = \"\(prop.encodeKey)\""
                : "case \(prop.name)"
        }.joined(separator: "\n    ")

        return """
        enum CodingKeys: String, CodingKey {
            \(raw: cases)
        }
        """
    }

    func genDecoderInitializer(isClass: Bool, isOverride: Bool = false) -> DeclSyntax {
        let body = memberProperties.compactMap { prop -> String? in

            guard !prop.isLetConstant else { return nil }

            let cleanType = prop.type.replacingOccurrences(of: "?", with: "").trimmingCharacters(in: .whitespaces)
            let keys = prop.decodeKeys

            if keys.count == 1 {

                let strKey = "\"\(keys[0])\""
                if prop.isOptional {
                    return "self.\(prop.name) = try container.decodeSmartIfPresent(\(cleanType).self, forStringKey: \(strKey))"
                } else if let defaultVal = prop.initializerExpr {
                    return "self.\(prop.name) = container.decodeSmart(\(cleanType).self, forStringKey: \(strKey), fallback: \(defaultVal))"
                } else {
                    return "self.\(prop.name) = try container.decodeSmart(\(cleanType).self, forStringKey: \(strKey))"
                }
            } else {

                let ifPresents = keys.map { "container.decodeSmartIfPresent(\(cleanType).self, forStringKey: \"\($0)\")" }

                if prop.isOptional {
                    return "self.\(prop.name) = try \(ifPresents.joined(separator: " ?? "))"
                } else if let defaultVal = prop.initializerExpr {
                    return "self.\(prop.name) = (try \(ifPresents.joined(separator: " ?? "))) ?? \(defaultVal)"
                } else {

                    let fallbacks = ifPresents.dropLast().joined(separator: " ?? ")
                    let lastKey = keys.last!
                    return "self.\(prop.name) = try \(fallbacks) ?? container.decodeSmart(\(cleanType).self, forStringKey: \"\(lastKey)\")"
                }
            }
        }.joined(separator: "\n        ")

        let modifier  = isClass ? "required public" : "public"
        let superCall = isOverride
            ? (body.isEmpty ? "try super.init(from: decoder)" : "\n        try super.init(from: decoder)")
            : ""

        return """
            \(raw: modifier) init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: NovaAnyKey.self)
                \(raw: body)\(raw: superCall)
            }
            """
    }

    func genEncodeFunction(isClass: Bool, isOverride: Bool = false) -> DeclSyntax {
        let body = memberProperties.map { prop in

            let strKey = "\"\(prop.encodeKey)\""
            return prop.isOptional
                ? "try container.encodeIfPresent(self.\(prop.name), forStringKey: \(strKey))"
                : "try container.encode(self.\(prop.name), forStringKey: \(strKey))"
        }.joined(separator: "\n        ")

        let modifier  = isOverride ? "override public" : "public"
        let superCall = isOverride
            ? (body.isEmpty ? "try super.encode(to: encoder)" : "\n        try super.encode(to: encoder)")
            : ""

        return """
            \(raw: modifier) func encode(to encoder: Encoder) throws {
                var container = encoder.container(keyedBy: NovaAnyKey.self)
                \(raw: body)\(raw: superCall)
            }
            """
    }

    func genMemberwiseInit(isClass: Bool, parentProperties: [ModelMemberProperty]? = nil) -> DeclSyntax {
        let parentProps = parentProperties ?? []
        let allProps    = parentProps + memberProperties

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

        let selfBodyStr = selfBody.isEmpty ? "" : "\(selfBody)\n        "

        let superCallLine: String
        if parentProperties != nil {
            let superArgs = parentProps
                .filter { !$0.isLetConstant }
                .map { "\($0.name): \($0.name)" }
                .joined(separator: ", ")
            superCallLine = "super.init(\(superArgs))"
        } else {
            superCallLine = ""
        }

        return """
            public init(\(raw: params)) {
                \(raw: selfBodyStr)\(raw: superCallLine)
            }
            """
    }
}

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

            let initializerExpr = variable.bindings.compactMap(\.initializer).first?.value.trimmedDescription

            let isLetConstant = variable.isLetBinding && initializerExpr != nil

            let names = variable.bindings.map(\.pattern).compactMap { $0.as(IdentifierPatternSyntax.self)?.identifier.text }

            for name in names {
                guard let type = variable.inferType else {
                    context.diagnose(.init(
                        node: variable,
                        message: NovaDiagnosticMessage(
                            message: "NovaCodable: 无法推断 '\(name)' 的类型，请显式标注（例如：var \(name): YourType）",
                            diagnosticID: .init(domain: "NovaCodable", id: "inferTypeFailed"),
                            severity: .error
                        )
                    ))
                    continue
                }

                result.append(ModelMemberProperty(
                    name: name,
                    type: type,
                    isOptional: variable.isOptionalType,
                    customKeys: customKeys,
                    initializerExpr: initializerExpr,
                    isLetConstant: isLetConstant
                ))
            }
        }

        return result
    }
}
