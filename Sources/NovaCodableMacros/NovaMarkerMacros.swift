//
//  File.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//
// 📌 目录位置：Sources/NovaCodableMacros/NovaMarkerMacros.swift
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - ：NovaKeyMacro 的实现
public struct NovaKeyMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // 重要概念：作为“标记”宏
        // @NovaKey 的作用仅仅是给属性打上一个标签（Marker），
        // 它的实际参数会被 NovaCodableMacro 读取。
        // 因此，NovaKeyMacro 本身不需要在旁边（Peer）生成任何额外的代码。
        return []
    }
}

public struct SerializedNameMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] { return [] }
}

public struct CodableIgnoreMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] { return [] }
}

public struct CodableDefaultMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        return []
    }
}
