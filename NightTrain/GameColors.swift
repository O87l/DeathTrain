import UIKit
import SwiftUI

/// The twelve fur colors for the heroes.
/// Muted pastels ONLY — no white, no black, no vivid colors (user's explicit rule).
/// New cases are appended so existing raw values (persisted in UserDefaults) stay stable.
enum HeroColor: Int, CaseIterable {
    case dustyBlue = 0
    case dustyPink
    case sageGreen
    case lavender
    case peach
    case butterYellow
    case dustyTeal
    case mutedCoral
    case lilacGrey
    case paleOlive
    case powderRose
    case mutedSky

    var displayName: String {
        switch self {
        case .dustyBlue:   return "Dusty Blue"
        case .dustyPink:   return "Dusty Pink"
        case .sageGreen:   return "Sage Green"
        case .lavender:    return "Lavender"
        case .peach:       return "Peach"
        case .butterYellow: return "Butter Yellow"
        case .dustyTeal:   return "Dusty Teal"
        case .mutedCoral:  return "Muted Coral"
        case .lilacGrey:   return "Lilac Grey"
        case .paleOlive:   return "Pale Olive"
        case .powderRose:  return "Powder Rose"
        case .mutedSky:    return "Muted Sky"
        }
    }

    /// Hex value of the fur color.
    /// v3: every color deepened into its dusk version (same hue family,
    /// markedly darker and moodier) — still no white, no black, no vivid.
    var hex: UInt32 {
        switch self {
        case .dustyBlue:   return 0x54708C
        case .dustyPink:   return 0x96626E
        case .sageGreen:   return 0x66785C
        case .lavender:    return 0x6E6394
        case .peach:       return 0xA97850
        case .butterYellow: return 0xAB9257
        case .dustyTeal:   return 0x4E7A72
        case .mutedCoral:  return 0x9C6550
        case .lilacGrey:   return 0x776C7C
        case .paleOlive:   return 0x7D8060
        case .powderRose:  return 0x9A767C
        case .mutedSky:    return 0x5F7684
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

    var displayName: String {
        switch self {
        case .pineForest:     return "Pine Forest"
        case .mistyMountains: return "Misty Mountains"
        case .hauntedHollow:  return "Haunted Hollow"
        }
    }

    var subtitle: String {
        switch self {
        case .pineForest:     return "The night ride begins"
        case .mistyMountains: return "Cold peaks, thick fog"
        case .hauntedHollow:  return "Dead trees, pale moon"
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

    static let gemCore = UIColor(hex: 0x7FE7DC)
    static let gemDeep = UIColor(hex: 0x2BB3A3)

    static let nightTop = UIColor(hex: 0x0B1026)
    static let nightMid = UIColor(hex: 0x16264D)
    static let nightHorizon = UIColor(hex: 0x2C4A73)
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
