// The Swift Programming Language
// https://docs.swift.org/swift-book


// 1. 核心宏：用于 Struct 和 独立的 Class
@attached(member, names: named(CodingKeys), named(init(from:)), named(encode(to:)), arbitrary)
@attached(extension, conformances: Codable)
public macro Codable(memberwiseInit: Bool = true) = #externalMacro(module: "NovaCodableMacros", type: "CodableMacro")

// 2. 子类宏：用于继承了 Codable 父类的 Class，自动处理 super 调用
@attached(member, names: named(CodingKeys), named(init(from:)), named(encode(to:)), arbitrary)
public macro CodableSubclass() = #externalMacro(module: "NovaCodableMacros", type: "CodableSubclassMacro")

// 3. 别名宏：安卓 Gson 风格映射
@attached(peer)
public macro SerializedName(_ name: String) = #externalMacro(module: "NovaCodableMacros", type: "SerializedNameMacro")

// 4. 忽略宏：不参与解析与编码
@attached(peer)
public macro CodableIgnore() = #externalMacro(module: "NovaCodableMacros", type: "CodableIgnoreMacro")

// 5. 枚举安全容错宏：用于 Enum，自动处理未知值防崩溃
@attached(member, names: named(init(from:)), named(encode(to:)))
@attached(extension, conformances: Codable)
public macro CodableEnum() = #externalMacro(module: "NovaCodableMacros", type: "CodableEnumMacro")

// 6. 枚举默认值标记：配合 CodableEnum 使用
@attached(peer)
public macro CodableDefault() = #externalMacro(module: "NovaCodableMacros", type: "CodableDefaultMacro")
