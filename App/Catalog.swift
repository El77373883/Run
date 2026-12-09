import UIKit

// MARK: - Tipos del catálogo
enum Category: Int, CaseIterable {
    case character, outfit, backpack, effect
    var title: String { ["Personajes", "Atuendos", "Mochilas", "Efectos"][rawValue] }
}

enum Rarity: Int {
    case common, rare, epic, legendary
    var name: String { ["Común", "Raro", "Épico", "Legendario"][rawValue] }
    var color: UIColor {
        switch self {
        case .common: return UIColor(red: 0.62, green: 0.66, blue: 0.7, alpha: 1)
        case .rare: return UIColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
        case .epic: return UIColor(red: 0.68, green: 0.3, blue: 1, alpha: 1)
        case .legendary: return UIColor(red: 1, green: 0.62, blue: 0.1, alpha: 1)
        }
    }
}

enum HairStyle { case short, ponytail, spiky, afro, bald }
enum HatStyle { case none, cap, beanie, crown, headphones, headband }
enum BackpackStyle { case none, classic, school, jetpack, wings, skateboard, guitar }
enum EffectStyle { case none, dust, sparks, fire, rainbow, lightning, stars }

struct CharacterDef {
    let skin: UIColor
    let hair: UIColor
    let hairStyle: HairStyle
    var metallic = false
    var eyeGlow: UIColor? = nil
    var build: Float = 1
}

struct OutfitDef {
    let shirt: UIColor
    let pants: UIColor
    let shoes: UIColor
    let hat: HatStyle
    let hatColor: UIColor
    var metal: CGFloat = 0
    var glow: UIColor? = nil
}

struct ShopItem {
    let id: String
    let name: String
    let icon: String
    let category: Category
    let rarity: Rarity
    let price: Int
}

private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }

// MARK: - Catálogo
enum Catalog {
    static let items: [ShopItem] = [
        // Personajes
        ShopItem(id: "c_alex", name: "Alex", icon: "🧑", category: .character, rarity: .common, price: 0),
        ShopItem(id: "c_mia", name: "Mia", icon: "👩‍🦰", category: .character, rarity: .common, price: 300),
        ShopItem(id: "c_kenji", name: "Kenji", icon: "🧑‍🎤", category: .character, rarity: .rare, price: 800),
        ShopItem(id: "c_zoe", name: "Zoe", icon: "👩🏾‍🦱", category: .character, rarity: .rare, price: 800),
        ShopItem(id: "c_tony", name: "Tony", icon: "👨🏻‍🦲", category: .character, rarity: .epic, price: 2000),
        ShopItem(id: "c_robo", name: "Robo-X", icon: "🤖", category: .character, rarity: .legendary, price: 5000),
        // Atuendos
        ShopItem(id: "o_urbano", name: "Urbano", icon: "👕", category: .outfit, rarity: .common, price: 0),
        ShopItem(id: "o_deportivo", name: "Deportivo", icon: "🏃", category: .outfit, rarity: .common, price: 250),
        ShopItem(id: "o_invierno", name: "Invierno", icon: "🧣", category: .outfit, rarity: .rare, price: 700),
        ShopItem(id: "o_ninja", name: "Ninja", icon: "🥷", category: .outfit, rarity: .rare, price: 900),
        ShopItem(id: "o_dj", name: "DJ", icon: "🎧", category: .outfit, rarity: .epic, price: 1800),
        ShopItem(id: "o_neon", name: "Neón", icon: "💡", category: .outfit, rarity: .epic, price: 2200),
        ShopItem(id: "o_rey", name: "Rey Dorado", icon: "👑", category: .outfit, rarity: .legendary, price: 6000),
        // Mochilas
        ShopItem(id: "b_none", name: "Ninguna", icon: "🚫", category: .backpack, rarity: .common, price: 0),
        ShopItem(id: "b_clasica", name: "Clásica", icon: "🎒", category: .backpack, rarity: .common, price: 0),
        ShopItem(id: "b_escolar", name: "Escolar", icon: "📚", category: .backpack, rarity: .common, price: 300),
        ShopItem(id: "b_patineta", name: "Patineta", icon: "🛹", category: .backpack, rarity: .rare, price: 900),
        ShopItem(id: "b_guitarra", name: "Guitarra", icon: "🎸", category: .backpack, rarity: .epic, price: 1600),
        ShopItem(id: "b_jetpack", name: "Jetpack", icon: "🚀", category: .backpack, rarity: .epic, price: 2500),
        ShopItem(id: "b_alas", name: "Alas de ángel", icon: "🪽", category: .backpack, rarity: .legendary, price: 5500),
        // Efectos al correr
        ShopItem(id: "e_none", name: "Ninguno", icon: "🚫", category: .effect, rarity: .common, price: 0),
        ShopItem(id: "e_polvo", name: "Polvo", icon: "💨", category: .effect, rarity: .common, price: 200),
        ShopItem(id: "e_chispas", name: "Chispas", icon: "✨", category: .effect, rarity: .rare, price: 800),
        ShopItem(id: "e_estrellas", name: "Estrellas", icon: "⭐️", category: .effect, rarity: .rare, price: 1000),
        ShopItem(id: "e_fuego", name: "Fuego", icon: "🔥", category: .effect, rarity: .epic, price: 2000),
        ShopItem(id: "e_arcoiris", name: "Arcoíris", icon: "🌈", category: .effect, rarity: .epic, price: 2500),
        ShopItem(id: "e_rayo", name: "Electricidad", icon: "⚡️", category: .effect, rarity: .legendary, price: 5000)
    ]

    static let characters: [String: CharacterDef] = [
        "c_alex": CharacterDef(skin: rgb(0.86, 0.64, 0.5), hair: rgb(0.25, 0.15, 0.08), hairStyle: .short),
        "c_mia": CharacterDef(skin: rgb(0.96, 0.78, 0.66), hair: rgb(0.75, 0.25, 0.1), hairStyle: .ponytail, build: 0.92),
        "c_kenji": CharacterDef(skin: rgb(0.93, 0.76, 0.6), hair: rgb(0.05, 0.05, 0.08), hairStyle: .spiky),
        "c_zoe": CharacterDef(skin: rgb(0.45, 0.29, 0.2), hair: rgb(0.08, 0.05, 0.04), hairStyle: .afro, build: 0.94),
        "c_tony": CharacterDef(skin: rgb(0.8, 0.58, 0.45), hair: rgb(0.1, 0.08, 0.06), hairStyle: .bald, build: 1.12),
        "c_robo": CharacterDef(skin: rgb(0.72, 0.75, 0.8), hair: rgb(0.2, 0.2, 0.22), hairStyle: .bald,
                               metallic: true, eyeGlow: rgb(0.1, 0.9, 1))
    ]

    static let outfits: [String: OutfitDef] = [
        "o_urbano": OutfitDef(shirt: rgb(0.95, 0.35, 0.12), pants: rgb(0.15, 0.22, 0.42), shoes: rgb(0.95, 0.95, 0.95),
                              hat: .cap, hatColor: rgb(0.1, 0.5, 0.95)),
        "o_deportivo": OutfitDef(shirt: rgb(0.1, 0.65, 0.35), pants: rgb(0.12, 0.12, 0.14), shoes: rgb(0.95, 0.85, 0.1),
                                 hat: .headband, hatColor: rgb(0.95, 0.95, 0.95)),
        "o_invierno": OutfitDef(shirt: rgb(0.85, 0.9, 0.97), pants: rgb(0.3, 0.42, 0.6), shoes: rgb(0.45, 0.3, 0.2),
                                hat: .beanie, hatColor: rgb(0.85, 0.15, 0.2)),
        "o_ninja": OutfitDef(shirt: rgb(0.08, 0.08, 0.1), pants: rgb(0.08, 0.08, 0.1), shoes: rgb(0.15, 0.15, 0.17),
                             hat: .headband, hatColor: rgb(0.85, 0.1, 0.1)),
        "o_dj": OutfitDef(shirt: rgb(0.55, 0.15, 0.75), pants: rgb(0.1, 0.1, 0.12), shoes: rgb(0.95, 0.95, 0.95),
                          hat: .headphones, hatColor: rgb(0.1, 0.1, 0.12), glow: rgb(0.25, 0.05, 0.35)),
        "o_neon": OutfitDef(shirt: rgb(1, 0.2, 0.7), pants: rgb(0.05, 0.9, 0.9), shoes: rgb(0.95, 1, 0.2),
                            hat: .cap, hatColor: rgb(0.05, 0.9, 0.9), glow: rgb(0.5, 0.05, 0.3)),
        "o_rey": OutfitDef(shirt: rgb(1, 0.78, 0.25), pants: rgb(0.55, 0.08, 0.12), shoes: rgb(1, 0.78, 0.25),
                           hat: .crown, hatColor: rgb(1, 0.8, 0.2), metal: 0.9, glow: rgb(0.25, 0.16, 0))
    ]

    static let backpacks: [String: BackpackStyle] = [
        "b_none": .none, "b_clasica": .classic, "b_escolar": .school, "b_patineta": .skateboard,
        "b_guitarra": .guitar, "b_jetpack": .jetpack, "b_alas": .wings
    ]

    static let effects: [String: EffectStyle] = [
        "e_none": .none, "e_polvo": .dust, "e_chispas": .sparks, "e_estrellas": .stars,
        "e_fuego": .fire, "e_arcoiris": .rainbow, "e_rayo": .lightning
    ]

    static func item(_ id: String) -> ShopItem? { items.first { $0.id == id } }
    static func items(in c: Category) -> [ShopItem] { items.filter { $0.category == c } }
}

// MARK: - Apariencia equipada
struct Look: Equatable {
    var character = "c_alex"
    var outfit = "o_urbano"
    var backpack = "b_clasica"
    var effect = "e_none"

    init() {}

    init(dict: [String: Any]?) {
        self.init()
        if let s = dict?["c"] as? String, Catalog.characters[s] != nil { character = s }
        if let s = dict?["o"] as? String, Catalog.outfits[s] != nil { outfit = s }
        if let s = dict?["b"] as? String, Catalog.backpacks[s] != nil { backpack = s }
        if let s = dict?["e"] as? String, Catalog.effects[s] != nil { effect = s }
    }

    var dict: [String: String] { ["c": character, "o": outfit, "b": backpack, "e": effect] }

    func id(for c: Category) -> String {
        switch c {
        case .character: return character
        case .outfit: return outfit
        case .backpack: return backpack
        case .effect: return effect
        }
    }

    func with(_ item: ShopItem) -> Look {
        var l = self
        switch item.category {
        case .character: l.character = item.id
        case .outfit: l.outfit = item.id
        case .backpack: l.backpack = item.id
        case .effect: l.effect = item.id
        }
        return l
    }
}

// MARK: - Inventario y monedas (se guarda en el iPhone)
final class Inventory {
    static let shared = Inventory()
    private let d = UserDefaults.standard
    private(set) var coins: Int
    private(set) var owned: Set<String>
    private(set) var look: Look

    private init() {
        if d.object(forKey: "wallet") == nil { d.set(500, forKey: "wallet") } // regalo de bienvenida
        coins = d.integer(forKey: "wallet")
        var o = Set(d.stringArray(forKey: "owned") ?? [])
        for it in Catalog.items where it.price == 0 { o.insert(it.id) }
        owned = o
        var l = Look(dict: d.dictionary(forKey: "look"))
        if !o.contains(l.character) { l.character = "c_alex" }
        if !o.contains(l.outfit) { l.outfit = "o_urbano" }
        if !o.contains(l.backpack) { l.backpack = "b_clasica" }
        if !o.contains(l.effect) { l.effect = "e_none" }
        look = l
    }

    func owns(_ id: String) -> Bool { owned.contains(id) }

    func add(_ n: Int) {
        guard n > 0 else { return }
        coins += n
        d.set(coins, forKey: "wallet")
    }

    func buy(_ item: ShopItem) -> Bool {
        guard !owns(item.id), coins >= item.price else { return false }
        coins -= item.price
        owned.insert(item.id)
        d.set(coins, forKey: "wallet")
        d.set(Array(owned), forKey: "owned")
        return true
    }

    func equip(_ item: ShopItem) {
        guard owns(item.id) else { return }
        look = look.with(item)
        d.set(look.dict, forKey: "look")
    }
}
