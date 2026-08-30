import Foundation
import NovaCodable

// MARK: - Enums

@CodableEnum
enum DemoGender: String {
    case male = "MALE"
    case female = "FEMALE"

    @CodableDefault
    case unknown = "UNKNOWN"
}

@CodableEnum
enum DemoRoomStatus: Int {
    case closed = 0
    case live = 1
    case locked = 2

    @CodableDefault
    case unknown = -1
}

@CodableEnum
enum DemoPayChannel: String {
    case apple = "APPLE"
    case google = "GOOGLE"
    case wallet = "WALLET"

    @CodableDefault
    case unknown = "UNKNOWN"
}

// MARK: - Nested leaf models

@Codable
final class DemoMedal {
    var medalId: String = ""
    var medalName: String = ""
    var iconUrl: String = ""
}

@Codable
final class DemoThumbnail {
    @SerializedName("url", "image_url", "imageUrl")
    var url: String = ""

    var width: Int = 0
    var height: Int = 0
}

// MARK: - Basic user (single + multi alias)

@Codable
final class DemoUser {
    var id: String = ""
    /// Smart coercion: backend may send Int
    var code: String = ""
    var nickname: String = "未命名用户"
    var avatar: String? = nil

    /// 多别名：解码按顺序尝试；编码输出第一个 `country_code`
    @SerializedName("country_code", "countryCode")
    var countryCode: String = ""

    var gender: DemoGender = .unknown
    var medals: [DemoMedal]? = nil

    @CodableIgnore
    var localCacheTimestamp: Int = 0
}

// MARK: - Multi-alias / mixed backend shapes

@Codable
final class DemoProfile {
    @SerializedName("user_id", "userId", "uid")
    var userId: String = ""

    @SerializedName("nick_name", "nickname", "name")
    var nickname: String = ""

    @SerializedName("avatar_url", "avatarUrl", "avatar")
    var avatarURL: String? = nil

    @SerializedName("is_vip", "isVip", "vip")
    var isVIP: Bool = false

    @SerializedName("follow_count", "followCount")
    var followCount: Int = 0

    var thumbnails: [DemoThumbnail]? = nil
}

// MARK: - Smart type coercion

@Codable
final class DemoCoercion {
    var asString: String = ""
    var asInt: Int = 0
    var asDouble: Double = 0
    var asBool: Bool = false
    var optionalString: String? = nil
}

@Codable
final class DemoBoolMatrix {
    var fromTrue: Bool = false
    var fromOne: Bool = false
    var fromYes: Bool = false
    var fromFalse: Bool = true
    var fromZero: Bool = true
    var fromNo: Bool = true
}

// MARK: - API envelope / list / nested

@Codable
final class DemoUserListResponse {
    var code: Int = 0
    var message: String = "ok"
    var data: [DemoUser] = []
}

@Codable
final class DemoRoomInfo {
    var roomId: String = ""
    var title: String = "未命名房间"
    var status: DemoRoomStatus = .unknown
    var owner: DemoProfile? = nil
    var guests: [DemoProfile] = []
}

@Codable
final class DemoOrder {
    var orderId: String = ""

    @SerializedName("pay_channel", "payChannel", "channel")
    var payChannel: DemoPayChannel = .unknown

    @SerializedName("amount", "pay_amount")
    var amount: Double = 0

    @SerializedName("created_at", "createdAt", "createTime")
    var createdAt: Int64 = 0

    var extra: DemoOrderExtra? = nil
}

@Codable
final class DemoOrderExtra {
    @SerializedName("promo_code", "promoCode")
    var promoCode: String? = nil

    var remark: String = ""
}

// MARK: - Struct model

@Codable
struct DemoAppConfig {
    var appId: String = ""
    var minVersion: String = "1.0.0"
    var features: [String] = []

    @SerializedName("force_update", "forceUpdate")
    var forceUpdate: Bool = false
}

// MARK: - Inheritance

@Codable
class DemoBaseEvent {
    var eventId: String = ""
    var createTime: Int = 0

    public init() {}
}

@CodableSubclass
final class DemoGiftEvent: DemoBaseEvent {
    var giftId: String = ""
    var giftName: String = ""
    var giftNum: Int = 1

    @SerializedName("sender_id", "senderId")
    var senderId: String = ""

    public override init() {
        super.init()
    }
}

@CodableSubclass
final class DemoChatEvent: DemoBaseEvent {
    var text: String = ""

    @SerializedName("from_user", "fromUser")
    var fromUser: DemoProfile? = nil

    public override init() {
        super.init()
    }
}

// MARK: - memberwiseInit: false

@Codable(memberwiseInit: false)
final class DemoBackpack {
    var categoryId: String = ""
    var categoryName: String = ""

    public init() {}
}

// MARK: - Null / empty edge cases

@Codable
final class DemoNullableBag {
    var title: String = "default-title"
    var subtitle: String? = nil
    var tags: [String]? = nil
    var items: [DemoMedal] = []
}
