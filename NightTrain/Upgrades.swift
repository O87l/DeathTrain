import SpriteKit
import Foundation

/// The four upgrade tracks, bought with gems between waves.
enum UpgradeKind: CaseIterable {
    case damage, fireRate, armor, turret

    var title: String {
        switch self {
        case .damage:  return "Rifle Damage"
        case .fireRate: return "Fire Rate"
        case .armor:   return "Train Armor"
        case .turret:  return "Wagon Turret"
        }
    }

    var subtitle: String {
        switch self {
        case .damage:  return "+4 damage per shot"
        case .fireRate: return "+0.8 shots / second"
        case .armor:   return "+40 max HP & repair 40"
        case .turret:  return "Auto-gun on the cab roof"
        }
    }

    var maxLevel: Int {
        switch self {
        case .damage:  return 12
        case .fireRate: return 10
        case .armor:   return 10
        case .turret:  return 3
        }
    }

    /// Gem cost to go from `level` to `level + 1`.
    func cost(fromLevel level: Int) -> Int {
        let base: Double
        let growth: Double
        switch self {
        case .damage:  base = 15; growth = 1.55
        case .fireRate: base = 20; growth = 1.60
        case .armor:   base = 25; growth = 1.60
        case .turret:  base = 50; growth = 1.90
        }
        return Int((base * pow(growth, Double(level))).rounded())
    }

    /// Node name used by the panel's buy buttons.
    var buttonName: String { "buy_\(self)" }
}

/// Special weapons found in golden crates dropped by spiders (v3).
/// The PLAYER hero only — helpers keep their rifles. Multipliers stack on
/// top of the upgrade stats. Equipping one replaces the current weapon;
/// there is no expiry timer.
enum WeaponKind {
    case rifle, scatter, rapid, cannon, burst

    var displayName: String {
        switch self {
        case .rifle:   return "RIFLE"
        case .scatter: return "SCATTERGUN"
        case .rapid:   return "RAPID FIRE"
        case .cannon:  return "HAND CANNON"
        case .burst:   return "BURST ×3"
        }
    }

    /// Fire-interval multiplier vs the base rifle.
    var intervalMultiplier: Double {
        switch self {
        case .rifle:   return 1.0
        case .scatter: return 1.8
        case .rapid:   return 0.45
        case .cannon:  return 2.2
        case .burst:   return 1.5
        }
    }

    /// Damage multiplier vs the base rifle (per projectile).
    var damageMultiplier: Double {
        switch self {
        case .rifle:   return 1.0
        case .scatter: return 0.55
        case .rapid:   return 0.55
        case .cannon:  return 3.2
        case .burst:   return 0.85
        }
    }
}

/// Player progression, derived stats computed from upgrade levels.
struct PlayerStats {
    var damageLevel = 0
    var fireRateLevel = 0
    var armorLevel = 0
    /// Legacy field (v3's panel turret track). v4 grants the turret via the
    /// station portal instead — this stays only so old code paths compile;
    /// nothing reads it for gating anymore.
    var turretLevel = 0

    func level(of kind: UpgradeKind) -> Int {
        switch kind {
        case .damage:  return damageLevel
        case .fireRate: return fireRateLevel
        case .armor:   return armorLevel
        case .turret:  return turretLevel
        }
    }

    mutating func apply(_ kind: UpgradeKind) {
        switch kind {
        case .damage:  damageLevel += 1
        case .fireRate: fireRateLevel += 1
        case .armor:   armorLevel += 1
        case .turret:  turretLevel += 1
        }
    }

    var rifleDamage: Double { 10 + Double(damageLevel) * 4 }
    var fireRate: Double { 4.0 + Double(fireRateLevel) * 0.8 }        // shots / second
    var maxTrainHP: Double { 100 + Double(armorLevel) * 40 }
    var helperDamage: Double { 6 + Double(damageLevel) * 1.5 }
    var helperFireRate: Double { 1.2 }                                 // shots / second
    /// v4: the turret arrives with the armoured form (station portal), and
    /// its damage scales with the DAMAGE upgrade instead of its own track.
    var turretDamage: Double { 8 + Double(damageLevel) * 2 }
    var turretFireRate: Double { 2.1 }                                 // shots / second
}

/// Full-screen panel shown between waves: spend gems, then start the next wave.
/// v4: reskinned as the STATION's portal-enhancement panel (cyan accents).
/// Buttons are named nodes ("buy_<kind>", "next_wave"); GameScene hit-tests
/// them at scene level and calls back into `refresh`/`show`/`hide`.
final class UpgradePanel: SKNode {

    private let gemsLabel: SKLabelNode
    private var rows: [UpgradeKind: (level: SKLabelNode, cost: SKLabelNode, button: SKNode)] = [:]

    /// The tracks sold at the station. The Turret is NOT sold anymore — it
    /// arrives with the armoured form at the wave-2 station event.
    static let displayKinds: [UpgradeKind] = [.damage, .fireRate, .armor]

    init(size: CGSize) {
        gemsLabel = UIBuilder.label("💎 0", size: 22, color: UIColor(hex: 0x7FEFFF))
        super.init()

        let dim = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.45), size: size)
        dim.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dim.zPosition = -1
        addChild(dim)

        let panel = UIBuilder.panel(size: CGSize(width: 660, height: 440),
                                    fill: UIColor(hex: 0x0E2231), alpha: 0.96)
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(panel)

        let title = UIBuilder.label("⛽ STATION — PORTAL ENHANCEMENTS", size: 29,
                                    color: UIColor(hex: 0x7FEFFF))
        title.position = CGPoint(x: 0, y: 172)
        panel.addChild(title)
        // Cyan rule under the title
        let rule = SKSpriteNode(color: UIColor(hex: 0x37C8E8), size: CGSize(width: 420, height: 2))
        rule.position = CGPoint(x: 0, y: 148)
        rule.alpha = 0.7
        panel.addChild(rule)

        gemsLabel.position = CGPoint(x: 0, y: 118)
        panel.addChild(gemsLabel)

        // One row per upgrade track sold at the station
        let kinds = UpgradePanel.displayKinds
        for (index, kind) in kinds.enumerated() {
            let y = 58 - CGFloat(index) * 76
            let nameLabel = UIBuilder.label(kind.title, size: 22)
            nameLabel.horizontalAlignmentMode = .left
            nameLabel.position = CGPoint(x: -300, y: y + 12)
            panel.addChild(nameLabel)
            let subLabel = UIBuilder.label(kind.subtitle, size: 15,
                                           color: UIColor(hex: 0x9FB4D8), bold: false)
            subLabel.horizontalAlignmentMode = .left
            subLabel.position = CGPoint(x: -300, y: y - 14)
            panel.addChild(subLabel)
            let levelLabel = UIBuilder.label("Lv 0", size: 18, color: UIColor(hex: 0xC9D6F2))
            levelLabel.position = CGPoint(x: 92, y: y)
            panel.addChild(levelLabel)
            let button = UIBuilder.button(title: "", size: CGSize(width: 150, height: 48),
                                          fill: UIColor(hex: 0x2E7D5B), name: kind.buttonName, fontSize: 19)
            button.position = CGPoint(x: 218, y: y)
            panel.addChild(button)
            let costLabel = UIBuilder.label("", size: 19)
            costLabel.position = CGPoint(x: 218, y: y + 1)
            panel.addChild(costLabel)
            rows[kind] = (levelLabel, costLabel, button)
        }

        let next = UIBuilder.button(title: "NEXT WAVE ▶", size: CGSize(width: 280, height: 58),
                                    fill: UIColor(hex: 0x0E5A6E), name: "next_wave", fontSize: 24)
        next.position = CGPoint(x: 0, y: -172)
        panel.addChild(next)

        zPosition = 200
        isHidden = true
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    func refresh(stats: PlayerStats, gems: Int) {
        gemsLabel.text = "💎 \(gems)"
        for (kind, row) in rows {
            let level = stats.level(of: kind)
            row.level.text = "Lv \(level)"
            if level >= kind.maxLevel {
                row.cost.text = "MAX"
                row.button.alpha = 0.45
            } else {
                let cost = kind.cost(fromLevel: level)
                row.cost.text = "💎 \(cost)"
                row.button.alpha = gems >= cost ? 1.0 : 0.45
            }
        }
    }

    func show(stats: PlayerStats, gems: Int) {
        refresh(stats: stats, gems: gems)
        isHidden = false
        alpha = 0
        setScale(0.96)
        run(SKAction.group([
            SKAction.fadeIn(withDuration: 0.22),
            SKAction.scale(to: 1.0, duration: 0.22)
        ]))
    }

    func hide() {
        isHidden = true
    }
}
