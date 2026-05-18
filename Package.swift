// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription
import CompilerPluginSupport

let package = Package(
    name: "NovaCodable",
    // 🌟 1. 平台限制 (必须加)：宏展开在编译期依赖 macOS，运行期依赖 iOS 基础版本
    platforms: [
        .macOS(.v10_15),
        .iOS(.v13),
        .tvOS(.v13),
        .watchOS(.v6),
        .macCatalyst(.v13)
    ],
    // 🌟 2. 暴露给外部使用的产品
    products: [
        .library(
            name: "NovaCodable",
            targets: ["NovaCodable"]
        ),
    ],
    // 🌟 3. 依赖官方的 SwiftSyntax (必须是 5.9 以上)
    dependencies: [
        .package(url: "https://github.com/apple/swift-syntax.git", from: "600.0.1"),
    ],
    targets: [
        // 🌟 4. 宏的具体实现 (插件层)
        .macro(
            name: "NovaCodableMacros",
            dependencies: [
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax")
            ]
        ),
        // 🌟 5. 暴露给外部的 API 声明层 (依赖插件)
        .target(
            name: "NovaCodable",
            dependencies: ["NovaCodableMacros"]
        ),
        // 🌟 6. 沙盒测试 Target (用于你在本地 main.swift 里直接跑)
        .executableTarget(
            name: "NovaCodableClient",
            dependencies: ["NovaCodable"]
        ),
        // 🌟 7. 单元测试 Target
        .testTarget(
            name: "NovaCodableTests",
            dependencies: [
                "NovaCodableMacros",
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
            ]
        ),
    ]
)
