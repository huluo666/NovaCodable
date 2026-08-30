# NovaCodable Demo (iOS 17+)

交互式示例 App，用于验证 NovaCodable 宏与编解码行为。

## 打开方式

```bash
open Examples/NovaCodableDemo/NovaCodableDemo.xcodeproj
```

工程通过本地 SPM 依赖仓库根目录的 `NovaCodable` 包，无需额外配置远程地址。

## 内置示例

| 示例 | 覆盖能力 |
| --- | --- |
| 基础模型 | 默认值、可选、嵌套数组、Int→String |
| 多别名 · snake / camel / 同时存在 | `@SerializedName("country_code","countryCode")` |
| 多字段多别名 | 混用旧/新字段名 + 缩略图三别名 |
| 智能类型容错 | String / Int / Double / Bool 互转 |
| Bool 多形态 | true/1/yes 与 false/0/no |
| String / Int 枚举兜底 | `@CodableEnum` + `@CodableDefault` |
| 列表 Envelope | `{ code, message, data:[] }` |
| 深层嵌套房间 | 可选 owner + guests + 多别名 |
| 订单三别名 | channel / amount / createTime |
| Struct 模型 | `@Codable` 用于 struct |
| 继承礼物/聊天 | `@CodableSubclass` + 嵌套 Profile |
| 缺字段 / null / 空数组 | 默认值与可选 nil 省略 |
| 往返编解码 | encode → decode |
| `@CodableIgnore` | 本地字段不参与 JSON |
| `memberwiseInit: false` | 关闭全属性构造器 |

**别名约定**：解码按 `@SerializedName` 参数顺序依次尝试；编码始终输出第一个别名。

左侧选示例，右侧可改 JSON，点「运行」查看结果。

## 要求

- Xcode 15+（推荐与仓库一致的较新版本）
- iOS 17.0+ Simulator 或真机
