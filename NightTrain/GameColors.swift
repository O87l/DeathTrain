import UIKit
import SwiftUI

/// The four hero colors. v4.3 (user's order): DUSKY PRIMARY colors —
/// blue / green / red / yellow — on the user's own creature; the case names
/// and sprite file names are kept from v4, only the hues changed. Persisted as rawValue in UserDefaults; values
/// saved by older versions (4...11) no longer resolve and safely fall back
/// to the default (slateBlue) wherever the store decodes them.
enum HeroColor: Int, CaseIterable {
    case slateBlue = 0
    case sageGreen
    case violet
    case mauve

    var displayName: String {
        switch self {
        case .slateBlue: return "Blue"
        case .sageGreen: return "Green"
        case .violet:    return "Red"
        case .mauve:     return "Yellow"
        }
    }

    /// Name of the painted hero sprite in the Sprites folder.
    var spriteName: String {
        switch self {
        case .slateBlue: return "hero_blue"
        case .sageGreen: return "hero_green"
        case .violet:    return "hero_purple"
        case .mauve:     return "hero_mauve"
        }
    }

    /// Hex approximating the sprite's hood color (lobby swatches, previews,
    /// and the procedural fallback hero).
    var hex: UInt32 {
        switch self {
        case .slateBlue: return 0x40537F
        case .sageGreen: return 0x437C47
        case .violet:    return 0x7F4447
        case .mauve:     return 0x87774B
        }
    }

    var uiColor: UIColor { UIColor(hex: hex) }

    var swiftUIColor: Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255.0,
              green: Double((hex >> 8) & 0xFF) / 255.0,
              blue: Double(hex & 0xFF) / 255.0)
    }

    /// Slightly darker shade (outlines, shading).
    var darker: UIColor { uiColor.shiftedBrightness(by: -0.16) }
    /// Slightly lighter shade (highlights).
    var lighter: UIColor { uiColor.shiftedBrightness(by: 0.10) }
}

/// The three stages, five waves each, Death Spider boss on wave 5 of each.
/// Raw values double as the difficulty tier and the UserDefaults unlock index.
enum GameStage: Int, CaseIterable {
    case pineForest = 0
    case mistyMountains
    case hauntedHollow
    case backrooms
    case trainEater
    case monochrome
    case doorsHotel
    case rainbowDungeon
    case endlessStore
    case poppyFactory
    case bridgeWorm
    case obunga
    case banban
    case alphabetLore
    case windowMan
    case infirmary
    case shawarmaKiosk
    case doorsArchives

    var displayName: String {
        switch self {
        case .pineForest:     return "Pine Forest"
        case .mistyMountains: return "Misty Mountains"
        case .hauntedHollow:  return "Haunted Hollow"
        case .backrooms:      return "Backrooms"
        case .trainEater:     return "Train Eater"
        case .monochrome:     return "MONOCHROME"
        case .doorsHotel:     return "DOORS Hotel"
        case .rainbowDungeon: return "Rainbow Dungeon"
        case .endlessStore:   return "Endless Store"
        case .poppyFactory:   return "Poppy Factory"
        case .bridgeWorm:     return "Bridge Worm"
        case .obunga:         return "Obunga"
        case .banban:         return "Garten of Banban"
        case .alphabetLore:   return "Alphabet Lore"
        case .windowMan:      return "The Man from the Window"
        case .infirmary:      return "The Infirmary"
        case .shawarmaKiosk:  return "Scary Shawarma Kiosk"
        case .doorsArchives:  return "DOORS: The Archives"
        }
    }

    var subtitle: String {
        switch self {
        case .pineForest:     return "The night ride begins"
        case .mistyMountains: return "Cold peaks, thick fog"
        case .hauntedHollow:  return "Dead trees, pale moon"
        case .backrooms:      return "Yellow halls that never end"
        case .trainEater:     return "Something hungry rides the tunnel"
        case .monochrome:     return "Black shapes in a grey maze"
        case .doorsHotel:     return "Every door hides a sound"
        case .rainbowDungeon: return "Stone walls, bright monsters"
        case .endlessStore:   return "A store with no exit"
        case .poppyFactory:   return "The toys were never toys"
        case .bridgeWorm:     return "It moves under the bridge"
        case .obunga:         return "A face in the maze dark"
        case .banban:         return "The kindergarten is empty"
        case .alphabetLore:   return "The letters hunt at night"
        case .windowMan:      return "He watches the house"
        case .infirmary:      return "The ward never sleeps"
        case .shawarmaKiosk:  return "Open all night. Run."
        case .doorsArchives:  return "The deepest floor of all"
        }
    }
}

/// Shared palette constants used across the procedural art.
enum Palette {
    /// The hero's face — a light warm cream oval (the "window" in the hood).
    static let faceCream = UIColor(hex: 0xFFEFD9)
    static let faceOutline = UIColor(hex: 0xD9B48F)
    static let cheek = UIColor(hex: 0xF2A18E)
    static let eyeDark = UIColor(hex: 0x33261E)
    static let mouth = UIColor(hex: 0x7A3B2E)
    static let tongue = UIColor(hex: 0xD97B6C)

    static let ironDark = UIColor(hex: 0x23262C)
    static let ironMid = UIColor(hex: 0x3A3F47)
    static let ironLight = UIColor(hex: 0x565E68)
    static let brass = UIColor(hex: 0xC99635)
    static let brassLight = UIColor(hex: 0xE8BC5A)
    static let woodDark = UIColor(hex: 0x4A3220)
    static let woodMid = UIColor(hex: 0x6E4A2C)

    static let spiderBody = UIColor(hex: 0x2E2837)
    static let spiderDark = UIColor(hex: 0x201B29)
    static let spiderEye = UIColor(hex: 0xFF5252)

    /// v4: the game's one resource is the bright-GREEN gem from the video.
    static let gemCore = UIColor(hex: 0x8CF58A)
    static let gemDeep = UIColor(hex: 0x27A24B)

    /// v4 night sky (DESIGN-FROM-VIDEO.md): deep navy, no moon.
    static let nightTop = UIColor(hex: 0x060D1F)
    static let nightMid = UIColor(hex: 0x0A1A2E)
    static let nightHorizon = UIColor(hex: 0x0E2233)
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                  green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                  blue: CGFloat(hex & 0xFF) / 255.0,
                  alpha: 1.0)
    }

    /// Returns the color with its HSB brightness shifted by `delta` (-1...1).
    func shiftedBrightness(by delta: CGFloat) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: s, brightness: min(1, max(0, b + delta)), alpha: a)
    }
}
