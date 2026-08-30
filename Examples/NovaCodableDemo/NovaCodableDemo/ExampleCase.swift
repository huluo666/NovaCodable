import Foundation

struct ExampleCase: Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let sampleJSON: String
    let run: (Data) throws -> String

    static func == (lhs: ExampleCase, rhs: ExampleCase) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum DemoJSON {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    static let decoder = JSONDecoder()

    static func pretty(_ data: Data) -> String {
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
            let text = String(data: pretty, encoding: .utf8)
        else {
            return String(data: data, encoding: .utf8) ?? "<invalid utf8>"
        }
        return text
    }

    static func encodePretty<T: Encodable>(_ value: T) throws -> String {
        pretty(try encoder.encode(value))
    }
}

extension ExampleCase {
    static let all: [ExampleCase] = [
        .basicUser,
        .multiAliasSnakeFirst,
        .multiAliasCamelOnly,
        .multiAliasBothPresent,
        .profileMixedAliases,
        .smartCoercion,
        .boolMatrix,
        .enumFallback,
        .intEnumStatus,
        .apiListEnvelope,
        .nestedRoom,
        .orderMultiAlias,
        .structConfig,
        .subclassGift,
        .subclassChat,
        .missingFieldsKeepDefaults,
        .nullAndEmpty,
        .roundTripEncode,
        .ignoreField,
        .memberwiseInitOff,
    ]

    // MARK: - Basic

    static let basicUser = ExampleCase(
        id: "basic-user",
        title: "基础模型",
        summary: "默认值、可选、嵌套数组、Int→String",
        sampleJSON: """
        {
          "id": "63801",
          "code": 20001630,
          "nickname": "Nova",
          "avatar": "https://example.com/a.png",
          "country_code": "TR",
          "gender": "MALE",
          "medals": [
            { "medalId": "m1", "medalName": "Pioneer", "iconUrl": "https://example.com/m1.png" }
          ]
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ Decode OK
            id=\(user.id)
            code=\(user.code) (Int→String)
            nickname=\(user.nickname)
            avatar=\(user.avatar ?? "nil")
            countryCode=\(user.countryCode)
            gender=\(user.gender.rawValue)
            medals=\(user.medals?.count ?? 0)

            —— Encode（countryCode → country_code）——
            \(try DemoJSON.encodePretty(user))
            """
        }
    )

    // MARK: - Multi alias

    static let multiAliasSnakeFirst = ExampleCase(
        id: "alias-snake",
        title: "多别名 · snake_case",
        summary: "@SerializedName(\"country_code\",\"countryCode\") 命中第一个",
        sampleJSON: """
        {
          "id": "a1",
          "code": "100",
          "nickname": "Snake",
          "country_code": "CN",
          "gender": "FEMALE"
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ 命中 country_code
            countryCode=\(user.countryCode)

            —— Encode 始终写第一个别名 country_code ——
            \(try DemoJSON.encodePretty(user))
            """
        }
    )

    static let multiAliasCamelOnly = ExampleCase(
        id: "alias-camel",
        title: "多别名 · camelCase 兜底",
        summary: "仅有 countryCode 时按第二个别名解码",
        sampleJSON: """
        {
          "id": "a2",
          "code": "100",
          "nickname": "Camel",
          "countryCode": "US",
          "gender": "MALE"
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ 命中 countryCode（第二个别名）
            countryCode=\(user.countryCode)

            —— Encode 仍输出 country_code ——
            \(try DemoJSON.encodePretty(user))
            """
        }
    )

    static let multiAliasBothPresent = ExampleCase(
        id: "alias-both",
        title: "多别名 · 同时存在",
        summary: "两个 Key 都在时按声明顺序优先取第一个",
        sampleJSON: """
        {
          "id": "a3",
          "code": "100",
          "nickname": "Both",
          "country_code": "TR",
          "countryCode": "US",
          "gender": "MALE"
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ 优先 country_code（声明顺序第一）
            countryCode=\(user.countryCode)（期望 TR，不是 US）
            """
        }
    )

    static let profileMixedAliases = ExampleCase(
        id: "profile-aliases",
        title: "多字段多别名",
        summary: "user_id/nick_name/avatar_url/is_vip 等混用新旧字段名",
        sampleJSON: """
        {
          "uid": "u-88",
          "name": "Mixed",
          "avatar": "https://cdn/a.png",
          "vip": 1,
          "followCount": "128",
          "thumbnails": [
            { "image_url": "https://cdn/t1.png", "width": 100, "height": 100 },
            { "imageUrl": "https://cdn/t2.png", "width": "200", "height": 200 }
          ]
        }
        """,
        run: { data in
            let profile = try DemoJSON.decoder.decode(DemoProfile.self, from: data)
            return """
            ✅ Decode OK
            userId=\(profile.userId) ← uid
            nickname=\(profile.nickname) ← name
            avatarURL=\(profile.avatarURL ?? "nil") ← avatar
            isVIP=\(profile.isVIP) ← vip:1
            followCount=\(profile.followCount) ← "128"
            thumbnails=\(profile.thumbnails?.map(\.url).joined(separator: ", ") ?? "nil")

            —— Encode（各字段输出第一别名）——
            \(try DemoJSON.encodePretty(profile))
            """
        }
    )

    // MARK: - Coercion

    static let smartCoercion = ExampleCase(
        id: "smart-coercion",
        title: "智能类型容错",
        summary: "String/Int/Double/Bool 互相容错转换",
        sampleJSON: """
        {
          "asString": 12345,
          "asInt": "99",
          "asDouble": "3.14",
          "asBool": "yes",
          "optionalString": 42
        }
        """,
        run: { data in
            let model = try DemoJSON.decoder.decode(DemoCoercion.self, from: data)
            return """
            ✅ Decode OK
            asString=\(model.asString)
            asInt=\(model.asInt)
            asDouble=\(model.asDouble)
            asBool=\(model.asBool)
            optionalString=\(model.optionalString ?? "nil")

            —— Encode ——
            \(try DemoJSON.encodePretty(model))
            """
        }
    )

    static let boolMatrix = ExampleCase(
        id: "bool-matrix",
        title: "Bool 多形态容错",
        summary: "true/1/yes 与 false/0/no 字符串与数字",
        sampleJSON: """
        {
          "fromTrue": true,
          "fromOne": 1,
          "fromYes": "YES",
          "fromFalse": false,
          "fromZero": "0",
          "fromNo": "n"
        }
        """,
        run: { data in
            let model = try DemoJSON.decoder.decode(DemoBoolMatrix.self, from: data)
            return """
            ✅ Decode OK
            fromTrue=\(model.fromTrue)  (true)
            fromOne=\(model.fromOne)    (1)
            fromYes=\(model.fromYes)    ("YES")
            fromFalse=\(model.fromFalse) (false)
            fromZero=\(model.fromZero)  ("0")
            fromNo=\(model.fromNo)      ("n")
            """
        }
    )

    // MARK: - Enum

    static let enumFallback = ExampleCase(
        id: "enum-fallback",
        title: "String 枚举兜底",
        summary: "未知 gender 回退到 @CodableDefault",
        sampleJSON: """
        {
          "id": "1",
          "code": "c1",
          "nickname": "Guest",
          "country_code": "CN",
          "gender": "OTHER"
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ Decode OK
            gender raw = OTHER → \(user.gender.rawValue)（期望 UNKNOWN）
            """
        }
    )

    static let intEnumStatus = ExampleCase(
        id: "int-enum",
        title: "Int 枚举 + 字符串容错",
        summary: "status 可为 Int 或可解析的 String；未知值兜底",
        sampleJSON: """
        {
          "roomId": "r-1",
          "title": "Night Live",
          "status": "9",
          "guests": []
        }
        """,
        run: { data in
            let room = try DemoJSON.decoder.decode(DemoRoomInfo.self, from: data)
            let liveJSON = """
            {"roomId":"r-2","title":"Live","status":1,"guests":[]}
            """.data(using: .utf8)!
            let live = try DemoJSON.decoder.decode(DemoRoomInfo.self, from: liveJSON)
            return """
            ✅ status="9" → \(room.status.rawValue)（unknown=-1）
            ✅ status=1   → \(live.status.rawValue)（live=1）
            """
        }
    )

    // MARK: - Nested / list

    static let apiListEnvelope = ExampleCase(
        id: "api-list",
        title: "列表接口 Envelope",
        summary: "{ code, message, data:[User] } 常见网关响应",
        sampleJSON: """
        {
          "code": 0,
          "message": "success",
          "data": [
            {
              "id": "1",
              "code": 1001,
              "nickname": "A",
              "countryCode": "CN",
              "gender": "MALE"
            },
            {
              "id": "2",
              "code": "1002",
              "nickname": "B",
              "country_code": "JP",
              "gender": "X"
            }
          ]
        }
        """,
        run: { data in
            let resp = try DemoJSON.decoder.decode(DemoUserListResponse.self, from: data)
            let lines = resp.data.enumerated().map { idx, u in
                "[\(idx)] id=\(u.id) code=\(u.code) nick=\(u.nickname) country=\(u.countryCode) gender=\(u.gender.rawValue)"
            }.joined(separator: "\n")
            return """
            ✅ code=\(resp.code) message=\(resp.message) count=\(resp.data.count)
            \(lines)

            —— Encode ——
            \(try DemoJSON.encodePretty(resp))
            """
        }
    )

    static let nestedRoom = ExampleCase(
        id: "nested-room",
        title: "深层嵌套模型",
        summary: "房间 + 可选 owner + guests 数组 + 多别名",
        sampleJSON: """
        {
          "roomId": "room-9",
          "title": "Karaoke",
          "status": 1,
          "owner": {
            "user_id": "owner-1",
            "nick_name": "Host",
            "avatar_url": "https://cdn/host.png",
            "is_vip": true,
            "follow_count": 999
          },
          "guests": [
            { "userId": "g1", "nickname": "Guest1", "isVip": false, "followCount": 1 },
            { "uid": "g2", "name": "Guest2", "vip": "yes", "follow_count": "3" }
          ]
        }
        """,
        run: { data in
            let room = try DemoJSON.decoder.decode(DemoRoomInfo.self, from: data)
            return """
            ✅ roomId=\(room.roomId) status=\(room.status.rawValue)
            owner=\(room.owner?.nickname ?? "nil") vip=\(room.owner?.isVIP ?? false)
            guests=\(room.guests.map { "\($0.userId):\($0.nickname)" }.joined(separator: ", "))

            —— Encode ——
            \(try DemoJSON.encodePretty(room))
            """
        }
    )

    static let orderMultiAlias = ExampleCase(
        id: "order-alias",
        title: "订单 · 三别名 + 嵌套可选",
        summary: "pay_channel/amount/created_at 多写法 + extra",
        sampleJSON: """
        {
          "orderId": "ord-100",
          "channel": "GOOGLE",
          "pay_amount": "12.5",
          "createTime": "1710000000",
          "extra": {
            "promoCode": "SAVE10",
            "remark": "campaign"
          }
        }
        """,
        run: { data in
            let order = try DemoJSON.decoder.decode(DemoOrder.self, from: data)
            return """
            ✅ orderId=\(order.orderId)
            payChannel=\(order.payChannel.rawValue) ← channel
            amount=\(order.amount) ← pay_amount:"12.5"
            createdAt=\(order.createdAt) ← createTime:"1710000000"
            promo=\(order.extra?.promoCode ?? "nil") remark=\(order.extra?.remark ?? "")

            —— Encode（第一别名）——
            \(try DemoJSON.encodePretty(order))
            """
        }
    )

    static let structConfig = ExampleCase(
        id: "struct-config",
        title: "Struct 模型",
        summary: "@Codable 同样适用于 struct",
        sampleJSON: """
        {
          "appId": "com.nova.demo",
          "minVersion": "2.1.0",
          "features": ["live", "gift", "im"],
          "forceUpdate": 1
        }
        """,
        run: { data in
            let config = try DemoJSON.decoder.decode(DemoAppConfig.self, from: data)
            return """
            ✅ appId=\(config.appId)
            minVersion=\(config.minVersion)
            features=\(config.features.joined(separator: ", "))
            forceUpdate=\(config.forceUpdate)

            —— Encode ——
            \(try DemoJSON.encodePretty(config))
            """
        }
    )

    // MARK: - Inheritance

    static let subclassGift = ExampleCase(
        id: "subclass-gift",
        title: "继承 · 礼物事件",
        summary: "@Codable 基类 + @CodableSubclass + 别名",
        sampleJSON: """
        {
          "eventId": "evt-100",
          "createTime": 1710000000,
          "giftId": "g-88",
          "giftName": "Rocket",
          "giftNum": 3,
          "senderId": "u-1"
        }
        """,
        run: { data in
            let event = try DemoJSON.decoder.decode(DemoGiftEvent.self, from: data)
            return """
            ✅ eventId=\(event.eventId) createTime=\(event.createTime)
            gift=\(event.giftName) x\(event.giftNum)
            senderId=\(event.senderId)

            —— Encode ——
            \(try DemoJSON.encodePretty(event))
            """
        }
    )

    static let subclassChat = ExampleCase(
        id: "subclass-chat",
        title: "继承 · 聊天事件嵌套",
        summary: "子类内嵌套 Profile（多别名）",
        sampleJSON: """
        {
          "eventId": "evt-chat-1",
          "createTime": 1710001111,
          "text": "hello nova",
          "from_user": {
            "uid": "speaker",
            "nickname": "Speaker",
            "avatarUrl": "https://cdn/s.png",
            "isVip": "true",
            "follow_count": 10
          }
        }
        """,
        run: { data in
            let event = try DemoJSON.decoder.decode(DemoChatEvent.self, from: data)
            return """
            ✅ text=\(event.text)
            from=\(event.fromUser?.userId ?? "nil") /\(event.fromUser?.nickname ?? "")
            vip=\(event.fromUser?.isVIP ?? false)

            —— Encode ——
            \(try DemoJSON.encodePretty(event))
            """
        }
    )

    // MARK: - Defaults / null / ignore

    static let missingFieldsKeepDefaults = ExampleCase(
        id: "missing-defaults",
        title: "缺字段保留默认值",
        summary: "JSON 只给部分字段时，其余保留字面量默认值",
        sampleJSON: """
        {
          "id": "only-id"
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ Decode OK
            id=\(user.id)
            code=\(user.code.isEmpty ? "(empty default)" : user.code)
            nickname=\(user.nickname)
            countryCode=\(user.countryCode.isEmpty ? "(empty default)" : user.countryCode)
            gender=\(user.gender.rawValue)
            avatar=\(user.avatar == nil ? "nil" : user.avatar!)
            """
        }
    )

    static let nullAndEmpty = ExampleCase(
        id: "null-empty",
        title: "null / 空数组",
        summary: "可选为 null；非可选数组缺省为空；null 不覆盖有默认值字段需结合业务",
        sampleJSON: """
        {
          "title": "Feed",
          "subtitle": null,
          "tags": null,
          "items": []
        }
        """,
        run: { data in
            let bag = try DemoJSON.decoder.decode(DemoNullableBag.self, from: data)
            return """
            ✅ title=\(bag.title)
            subtitle=\(bag.subtitle == nil ? "nil" : bag.subtitle!)
            tags=\(bag.tags == nil ? "nil" : "\(bag.tags!)")
            items.count=\(bag.items.count)

            —— Encode（nil 可选字段应省略）——
            \(try DemoJSON.encodePretty(bag))
            """
        }
    )

    static let roundTripEncode = ExampleCase(
        id: "round-trip",
        title: "往返编解码",
        summary: "构造 → encode → decode；nil 不写入；Ignore 不落盘",
        sampleJSON: """
        {
          "_note": "此用例忽略输入 JSON，直接构造模型做 round-trip"
        }
        """,
        run: { _ in
            let user = DemoUser(
                id: "r1",
                code: "42",
                nickname: "RoundTrip",
                avatar: nil,
                countryCode: "US",
                gender: .female,
                medals: [DemoMedal(medalId: "m", medalName: "Gold", iconUrl: "u")]
            )
            user.localCacheTimestamp = 999

            let encoded = try DemoJSON.encoder.encode(user)
            let decoded = try DemoJSON.decoder.decode(DemoUser.self, from: encoded)

            return """
            ✅ Round-trip OK
            encoded:
            \(DemoJSON.pretty(encoded))

            decoded.localCacheTimestamp=\(decoded.localCacheTimestamp)（应为 0）
            decoded.countryCode=\(decoded.countryCode)
            decoded.medals=\(decoded.medals?.first?.medalName ?? "nil")
            """
        }
    )

    static let ignoreField = ExampleCase(
        id: "ignore-field",
        title: "@CodableIgnore",
        summary: "本地字段不参与 JSON 编解码",
        sampleJSON: """
        {
          "id": "ig-1",
          "code": "1",
          "nickname": "IgnoreMe",
          "country_code": "JP",
          "gender": "FEMALE",
          "localCacheTimestamp": 123456
        }
        """,
        run: { data in
            let user = try DemoJSON.decoder.decode(DemoUser.self, from: data)
            return """
            ✅ JSON 含 localCacheTimestamp=123456
            解码后=\(user.localCacheTimestamp)（应仍为 0）

            —— Encode（不应出现该字段）——
            \(try DemoJSON.encodePretty(user))
            """
        }
    )

    static let memberwiseInitOff = ExampleCase(
        id: "memberwise-off",
        title: "memberwiseInit: false",
        summary: "关闭全属性构造器，仅手写 init()",
        sampleJSON: """
        {
          "categoryId": "cat-1",
          "categoryName": "Gift"
        }
        """,
        run: { data in
            let bag = try DemoJSON.decoder.decode(DemoBackpack.self, from: data)
            let created = DemoBackpack()
            created.categoryId = "manual"
            created.categoryName = "Manual"

            return """
            ✅ Decode OK categoryId=\(bag.categoryId) name=\(bag.categoryName)

            Manual init():
            \(try DemoJSON.encodePretty(created))
            """
        }
    )
}
