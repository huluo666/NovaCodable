//
//  NovaCodablePlugin.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//

// 📌 目录位置：Sources/NovaCodableMacros/NovaCodablePlugin.swift
import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct NovaCodablePlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        CodableMacro.self,
        CodableSubclassMacro.self,     // 注册子类宏
        SerializedNameMacro.self,      // 注册安卓风格别名宏
        CodableIgnoreMacro.self,
        CodableEnumMacro.self,
        CodableDefaultMacro.self
    ]
}
