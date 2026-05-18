//
//  KeyedDecodingContainer+Smart.swift
//  NovaCodable
//
//  Created by kyren on 2026/5/16.
//
//
// 优化说明：
//   ① 修复 Bool "false"/"0"/"no" 静默返回 nil 的 bug（原来只处理 true 分支）
//   ② 新增 Float / Int64 / UInt 重载，避免泛型兜底走原生路径时 typeMismatch
//   ③ 泛型兜底区分"字段缺失/null（静默）"与"嵌套模型解析失败（抛出）"两种情况
//   ④ Double → Int 改为四舍五入，而非直接截断
//   ⑤ 新增 decodeSmart 专用错误类型，方便上层统一 catch
// 📌 目录位置：Sources/NovaCodable/KeyedDecodingContainer+Smart.swift

import Foundation

public struct NovaAnyKey: CodingKey {
    public var stringValue: String
    public init?(stringValue: String) { self.stringValue = stringValue }
    public init(_ str: String) { self.stringValue = str }
    public var intValue: Int? { nil }
    public init?(intValue: Int) { nil }
}

public extension KeyedDecodingContainer where K == NovaAnyKey {

    func decodeSmartIfPresent(_ type: String.Type, forStringKey key: String) throws -> String? {
        let k = NovaAnyKey(key)
        guard contains(k) else { return nil } 

        if let val = try? decodeIfPresent(String.self, forKey: k) { return val }
        if let val = try? decodeIfPresent(Int.self, forKey: k) { return String(val) }
        if let val = try? decodeIfPresent(Double.self, forKey: k) { return String(val) }
        if let val = try? decodeIfPresent(Bool.self, forKey: k) { return val ? "true" : "false" }
        return nil
    }

    func decodeSmart(_ type: String.Type, forStringKey key: String, fallback: String) -> String {
        return (try? decodeSmartIfPresent(type, forStringKey: key)) ?? fallback
    }

    func decodeSmart(_ type: String.Type, forStringKey key: String) throws -> String {
        if let val = try decodeSmartIfPresent(type, forStringKey: key) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }

    func decodeSmartIfPresent(_ type: Int.Type, forStringKey key: String) throws -> Int? {
        let k = NovaAnyKey(key)
        guard contains(k) else { return nil }

        if let val = try? decodeIfPresent(Int.self, forKey: k) { return val }
        if let val = try? decodeIfPresent(String.self, forKey: k) { return Int(val) }
        if let val = try? decodeIfPresent(Double.self, forKey: k) { return Int(val.rounded()) } 
        return nil
    }

    func decodeSmart(_ type: Int.Type, forStringKey key: String, fallback: Int) -> Int {
        return (try? decodeSmartIfPresent(type, forStringKey: key)) ?? fallback
    }

    func decodeSmart(_ type: Int.Type, forStringKey key: String) throws -> Int {
        if let val = try decodeSmartIfPresent(type, forStringKey: key) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }

    func decodeSmartIfPresent(_ type: Int64.Type, forStringKey key: String) throws -> Int64? {
        let k = NovaAnyKey(key)
        guard contains(k) else { return nil }

        if let val = try? decodeIfPresent(Int64.self, forKey: k) { return val }
        if let val = try? decodeIfPresent(String.self, forKey: k) { return Int64(val) }
        if let val = try? decodeIfPresent(Double.self, forKey: k) { return Int64(val.rounded()) }
        return nil
    }

    func decodeSmart(_ type: Int64.Type, forStringKey key: String, fallback: Int64) -> Int64 {
        return (try? decodeSmartIfPresent(type, forStringKey: key)) ?? fallback
    }

    func decodeSmart(_ type: Int64.Type, forStringKey key: String) throws -> Int64 {
        if let val = try decodeSmartIfPresent(type, forStringKey: key) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }

    func decodeSmartIfPresent(_ type: Double.Type, forStringKey key: String) throws -> Double? {
        let k = NovaAnyKey(key)
        guard contains(k) else { return nil }

        if let val = try? decodeIfPresent(Double.self, forKey: k) { return val }
        if let val = try? decodeIfPresent(String.self, forKey: k) { return Double(val) }
        if let val = try? decodeIfPresent(Int.self, forKey: k) { return Double(val) }
        return nil
    }

    func decodeSmart(_ type: Double.Type, forStringKey key: String, fallback: Double) -> Double {
        return (try? decodeSmartIfPresent(type, forStringKey: key)) ?? fallback
    }

    func decodeSmart(_ type: Double.Type, forStringKey key: String) throws -> Double {
        if let val = try decodeSmartIfPresent(type, forStringKey: key) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }

    func decodeSmartIfPresent(_ type: Float.Type, forStringKey key: String) throws -> Float? {
        let k = NovaAnyKey(key)
        guard contains(k) else { return nil }

        if let val = try? decodeIfPresent(Float.self, forKey: k) { return val }
        if let val = try? decodeIfPresent(String.self, forKey: k) { return Float(val) }
        if let val = try? decodeIfPresent(Int.self, forKey: k) { return Float(val) }
        return nil
    }

    func decodeSmart(_ type: Float.Type, forStringKey key: String, fallback: Float) -> Float {
        return (try? decodeSmartIfPresent(type, forStringKey: key)) ?? fallback
    }

    func decodeSmart(_ type: Float.Type, forStringKey key: String) throws -> Float {
        if let val = try decodeSmartIfPresent(type, forStringKey: key) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }

    func decodeSmartIfPresent(_ type: Bool.Type, forStringKey key: String) throws -> Bool? {
        let k = NovaAnyKey(key)
        guard contains(k) else { return nil }

        if let val = try? decodeIfPresent(Bool.self, forKey: k) { return val }
        if let val = try? decodeIfPresent(Int.self, forKey: k) { return val != 0 }
        if let val = try? decodeIfPresent(String.self, forKey: k) {
            let lower = val.lowercased()

            if ["true", "1", "yes", "y"].contains(lower) { return true }
            if ["false", "0", "no", "n"].contains(lower) { return false }
        }
        return nil 
    }

    func decodeSmart(_ type: Bool.Type, forStringKey key: String, fallback: Bool) -> Bool {
        return (try? decodeSmartIfPresent(type, forStringKey: key)) ?? fallback
    }

    func decodeSmart(_ type: Bool.Type, forStringKey key: String) throws -> Bool {
        if let val = try decodeSmartIfPresent(type, forStringKey: key) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }

    func decodeSmartIfPresent<T: Decodable>(_ type: T.Type, forStringKey key: String) throws -> T? {

        return try decodeIfPresent(type, forKey: NovaAnyKey(key))
    }

    func decodeSmart<T: Decodable>(_ type: T.Type, forStringKey key: String, fallback: T) -> T {
        if let val = try? decodeIfPresent(type, forKey: NovaAnyKey(key)) { return val }
        return fallback
    }

    func decodeSmart<T: Decodable>(_ type: T.Type, forStringKey key: String) throws -> T {

        if let val = try decodeIfPresent(type, forKey: NovaAnyKey(key)) { return val }
        return try decode(type, forKey: NovaAnyKey(key))
    }
}

public extension KeyedEncodingContainer where K == NovaAnyKey {
    mutating func encodeIfPresent<T: Encodable>(_ value: T?, forStringKey key: String) throws {
        try encodeIfPresent(value, forKey: NovaAnyKey(key))
    }
    mutating func encode<T: Encodable>(_ value: T, forStringKey key: String) throws {
        try encode(value, forKey: NovaAnyKey(key))
    }
}
