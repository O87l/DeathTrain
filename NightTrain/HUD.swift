import SpriteKit

/// Shared building blocks for the in-scene UI (HUD, panels, buttons).
/// Rounded shapes with a soft fake shadow: an offset dark copy behind the fill.
enum UIBuilder {

    /// A rounded panel with soft shadow. Returns a container node centered at `position`.
    static func panel(size: CGSize, fill: UIColor, alpha: CGFloat = 0.92,
                      cornerRadius: CGFloat = 18) -> SKNode {
        let container = SKNode()
        let shadow = SKShapeNode(rectOf: size, cornerRadius: cornerRadius)
        shadow.fillColor = UIColor.black.withAlphaComponent(0.35)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -5)
        container.addChild(shadow)
        let body = SKShapeNode(rectOf: size, cornerRadius: cornerRadius)
        body.fillColor = fill.withAlphaComponent(alpha)
        body.strokeColor = Palette.brass.withAlphaComponent(0.55)
        body.lineWidth = 1.5
        container.addChild(body)
        return container
    }

    /// A tappable rounded button. The returned node carries `name` for hit-testing.
    static func button(title: String, size: CGSize, fill: UIColor, name: String,
                       fontSize: CGFloat = 22, fontColor: UIColor = .white) -> SKNode {
        let container = SKNode()
        container.name = name
        let shadow = SKShapeNode(rectOf: size, cornerRadius: 12)
        shadow.fillColor = UIColor.black.withAlphaComponent(0.3)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -3)
        container.addChild(shadow)
        let body = SKShapeNode(rectOf: size, cornerRadius: 12)
        body.fillColor = fill
        body.strokeColor = UIColor.white.withAlphaComponent(0.2)
        body.lineWidth = 1.5
        container.addChild(body)
        let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
        label.text = title
        label.fontSize = fontSize
        label.fontColor = fontColor
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.position = CGPoint(x: 0, y: 1)
        container.addChild(label)
        return container
    }

    static func label(_ text: String, size: CGFloat, color: UIColor = .white,
                      bold: Bool = true) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: bold ? "AvenirNext-Bold" : "AvenirNext-Regular")
        label.text = text
        label.fontSize = size
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        return label
    }
}

/// The heads-up display: gem counter, wave number, train HP bar, boss bar,
/// and a pause button. All children of the scene (never shaken / scrolled).
final class HUDNode: SKNode {

    private let gemsLabel: SKLabelNode
    private let weaponLabel: SKLabelNode
    private let waveLabel: SKLabelNode
    private let hpFill: SKSpriteNode
    private let hpText: SKLabelNode
    private let bossBarGroup = SKNode()
    private let bossFill: SKSpriteNode
    private let hpMaxWidth: CGFloat = 284
    private let bossMaxWidth: CGFloat = 514

    init(size: CGSize) {
        // --- Gems (top-left) ---
        let gemPanel = UIBuilder.panel(size: CGSize(width: 158, height: 46),
                                       fill: UIColor(hex: 0x141C2C), alpha: 0.78, cornerRadius: 14)
        gemPanel.position = CGPoint(x: 92, y: size.height - 38)
        let gemIcon = SKSpriteNode(texture: TextureFactory.gem())
        gemIcon.size = CGSize(width: 27, height: 27)
        gemIcon.position = CGPoint(x: -58, y: 0)
        gemPanel.addChild(gemIcon)
        gemsLabel = UIBuilder.label("0", size: 24)
        gemsLabel.horizontalAlignmentMode = .left
        gemsLabel.position = CGPoint(x: -38, y: 0)
        gemPanel.addChild(gemsLabel)

        // --- Current weapon (under the gem counter, brass-framed) ---
        let weaponPanel = UIBuilder.panel(size: CGSize(width: 158, height: 34),
                                          fill: UIColor(hex: 0x141C2C), alpha: 0.78, cornerRadius: 12)
        weaponPanel.position = CGPoint(x: 92, y: size.height - 82)
        weaponLabel = UIBuilder.label("🔫 RIFLE", size: 16, color: UIColor(hex: 0xFFE9A8))
        weaponPanel.addChild(weaponLabel)

        // --- Wave (top-center) ---
        waveLabel = UIBuilder.label("WAVE 1", size: 30)
        waveLabel.position = CGPoint(x: size.width / 2, y: size.height - 36)
        waveLabel.fontColor = UIColor(hex: 0xEAF1FF)

        // --- Train HP (top-right) ---
        let hpPanel = UIBuilder.panel(size: CGSize(width: 330, height: 46),
                                      fill: UIColor(hex: 0x141C2C), alpha: 0.78, cornerRadius: 14)
        hpPanel.position = CGPoint(x: size.width - 218, y: size.height - 38)
        let hpTitle = UIBuilder.label("TRAIN", size: 15, color: UIColor(hex: 0x9FB4D8))
        hpTitle.horizontalAlignmentMode = .left
        hpTitle.position = CGPoint(x: -152, y: 0)
        hpPanel.addChild(hpTitle)
        let hpBG = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.5),
                                size: CGSize(width: hpMaxWidth - 64, height: 16))
        hpBG.anchorPoint = CGPoint(x: 0, y: 0.5)
        hpBG.position = CGPoint(x: -104, y: 0)
        hpPanel.addChild(hpBG)
        hpFill = SKSpriteNode(color: UIColor(hex: 0x7ED67E),
                              size: CGSize(width: hpMaxWidth - 64, height: 16))
        hpFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        hpFill.position = CGPoint(x: -104, y: 0)
        hpPanel.addChild(hpFill)
        hpText = UIBuilder.label("100", size: 14)
        hpText.position = CGPoint(x: 138, y: 0)
        hpPanel.addChild(hpText)

        // --- Boss bar (top-center, below the wave label) ---
        let bossTitle = UIBuilder.label("☠ DEATH SPIDER ☠", size: 17,
                                        color: UIColor(hex: 0xFF9A8A))
        bossTitle.position = CGPoint(x: 0, y: 20)
        bossBarGroup.addChild(bossTitle)
        let bossBG = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.55),
                                  size: CGSize(width: bossMaxWidth + 6, height: 17))
        bossBG.position = CGPoint(x: 0, y: -2)
        bossBarGroup.addChild(bossBG)
        bossFill = SKSpriteNode(color: UIColor(hex: 0xE5484D),
                                size: CGSize(width: bossMaxWidth, height: 13))
        bossFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        bossFill.position = CGPoint(x: -bossMaxWidth / 2, y: -2)
        bossBarGroup.addChild(bossFill)
        // Skull marker at the left end of the boss bar
        let skull = SKNode()
        let skullHead = SKShapeNode(circleOfRadius: 10)
        skullHead.fillColor = UIColor(hex: 0xE8E4DA)
        skullHead.strokeColor = UIColor.black.withAlphaComponent(0.4)
        skullHead.lineWidth = 1
        skull.addChild(skullHead)
        let jaw = SKShapeNode(rectOf: CGSize(width: 12, height: 7), cornerRadius: 2)
        jaw.fillColor = UIColor(hex: 0xE8E4DA)
        jaw.strokeColor = .clear
        jaw.position = CGPoint(x: 0, y: -9)
        skull.addChild(jaw)
        for ex in [-4, 4] as [CGFloat] {
            let eye = SKShapeNode(circleOfRadius: 2.6)
            eye.fillColor = UIColor(hex: 0xE5484D)
            eye.strokeColor = .clear
            eye.position = CGPoint(x: ex, y: 1)
            skull.addChild(eye)
        }
        let nose = SKShapeNode(circleOfRadius: 1.4)
        nose.fillColor = UIColor.black.withAlphaComponent(0.6)
        nose.strokeColor = .clear
        nose.position = CGPoint(x: 0, y: -3)
        skull.addChild(nose)
        skull.position = CGPoint(x: -bossMaxWidth / 2 - 18, y: -2)
        bossBarGroup.addChild(skull)
        bossBarGroup.position = CGPoint(x: size.width / 2, y: size.height - 96)
        bossBarGroup.isHidden = true

        // --- Pause button (top-right corner) ---
        let pause = UIBuilder.button(title: "II", size: CGSize(width: 46, height: 46),
                                     fill: UIColor(hex: 0x141C2C).withAlphaComponent(0.78),
                                     name: "btn_pause", fontSize: 17)
        pause.position = CGPoint(x: size.width - 36, y: size.height - 38)

        super.init()
        addChild(gemPanel)
        addChild(weaponPanel)
        addChild(waveLabel)
        addChild(hpPanel)
        addChild(bossBarGroup)
        addChild(pause)
        zPosition = 100
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    /// Scene-space position of the gem icon — gems fly here when collected.
    var gemTargetPoint: CGPoint { CGPoint(x: 34, y: 712) }

    func setGems(_ value: Int) {
        gemsLabel.text = "\(value)"
    }

    /// Current weapon name under the gem counter (v3 weapon drops).
    func setWeapon(_ name: String) {
        weaponLabel.text = "🔫 \(name)"
    }

    func setWave(_ wave: Int) {
        waveLabel.text = "WAVE \(wave)"
    }

    func setStageWave(stage: Int, wave: Int) {
        waveLabel.text = "STAGE \(stage) • WAVE \(wave)"
    }

    func setTrainHP(current: Double, max maximum: Double) {
        let fraction = max(0, current / maximum)
        hpFill.size.width = (hpMaxWidth - 64) * CGFloat(fraction)
        hpFill.color = fraction > 0.5 ? UIColor(hex: 0x7ED67E)
                       : (fraction > 0.25 ? UIColor(hex: 0xFFC46B) : UIColor(hex: 0xFF6B5E))
        hpText.text = "\(Int(ceil(current)))"
    }

    func showBossBar(_ show: Bool) {
        bossBarGroup.isHidden = !show
    }

    func setBossHP(fraction: CGFloat) {
        bossFill.size.width = bossMaxWidth * max(0, fraction)
    }
}
