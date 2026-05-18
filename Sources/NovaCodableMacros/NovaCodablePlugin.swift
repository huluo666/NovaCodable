//
//  NovaCodablePlugin.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//

import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct NovaCodablePlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        CodableMacro.self,
        CodableSubclassMacro.self,     
        SerializedNameMacro.self,      
        CodableIgnoreMacro.self,
        CodableEnumMacro.self,
        CodableDefaultMacro.self
    ]
}
