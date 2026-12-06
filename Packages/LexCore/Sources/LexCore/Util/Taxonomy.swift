import Foundation

/// A practice area. `name` equals the seed `domain` strings ("Data protection", "Intellectual property").
/// `icon` is an SF Symbol name; `color` is a design-token colour name (D1 maps it).
public struct Area: Codable, Sendable, Hashable {
    public var key: String
    public var name: String
    public var core: Bool
    public var icon: String
    public var color: String

    public init(key: String, name: String, core: Bool, icon: String, color: String) {
        self.key = key
        self.name = name
        self.core = core
        self.icon = icon
        self.color = color
    }
}

/// The only place area keys ⇄ domain names are mapped.
public enum Taxonomy {
    /// 10 tiles, 2 columns (A2).
    public static let areas: [Area] = [
        Area(key: "contract", name: "Contract", core: true, icon: "scalemass", color: "blue"),
        Area(key: "contract-statutes", name: "Contract statutes", core: true, icon: "book.closed", color: "purple"),
        Area(key: "commercial-torts", name: "Commercial torts", core: true, icon: "hammer", color: "orange"),
        Area(key: "ip", name: "Intellectual property", core: false, icon: "lightbulb", color: "purple"),
        Area(key: "data-protection", name: "Data protection", core: false, icon: "lock.shield", color: "green"),
        Area(key: "e-transactions", name: "Electronic transactions", core: false, icon: "globe", color: "blue"),
        Area(key: "consumer-protection", name: "Consumer protection", core: false, icon: "hand.raised", color: "orange"),
        Area(key: "digital-platforms", name: "Digital platforms", core: false, icon: "cart", color: "blue"),
        Area(key: "gambling", name: "Gambling", core: false, icon: "suit.club", color: "red"),
        Area(key: "health-products", name: "Health products", core: false, icon: "cross.case", color: "green"),
    ]

    /// All except gambling and health-products; ip and data-protection are on (they hold the seeds).
    public static let defaultAreaKeys: [String] =
        areas.map(\.key).filter { $0 != "gambling" && $0 != "health-products" }

    /// "Intellectual property" → "ip"; nil for non-area domains (e.g. "Practice" for nugget concepts).
    public static func areaKey(forDomain domain: String) -> String? {
        areas.first { $0.name.caseInsensitiveCompare(domain) == .orderedSame }?.key
    }

    /// Unknown keys (e.g. custom areas) fall back to the key itself.
    public static func name(forKey key: String) -> String {
        areas.first { $0.key == key }?.name ?? key
    }
}
