import SpriteKit

/// A spider enemy (v4 re-art). Every kind uses the one painted RED spider
/// from the video (DESIGN-FROM-VIDEO.md), scaled and tinted per kind; the
/// legs are baked into the sprite, so movement reads through a rapid
/// scuttle (small rotation oscillation + bob). The HP mini-bar matches the
/// video: white bar, RED fill, thin dark border, above the sprite.
/// Movement / biting / web-descent / spitting state is driven by GameScene.
/// Falls back to the per-kind procedural bodies if the sprite is missing.
///
/// Types: crawler (basic), speeder (small, fast, zigzags), webber (drops in
/// on a web thread), tank (huge, armored, slow, heavy bite), spitter (stops
/// at range and lobs venom blobs at the train).
final class SpiderNode: SKNode {

    enum Kind { case crawler, speeder, webber, tank, spitter }
    enum State { case descending, falling, crawling, biting, ranged }

    let kind: Kind
    var state: State
    var hp: Double
    let maxHp: Double
    var moveSpeed: CGFloat
    /// Where this spider stops to bite the train.
    var biteX: CGFloat = 786
    var biteDamage: Double = 4
    var biteTimer: Double = 0
    var gemValue: Int = 1
    /// v5 stage-1 polish: enemies attack from every side, not one lane.
    var fromLeft = false
    var leaping = false
    var leapPhase: Double = 0
    var leapBaseY: CGFloat = 206

    /// Spitter only: where it halts to lob venom, and its spit cooldown timer.
    var stopX: CGFloat = 1020
    var spitTimer: Double = 0
    /// Speeder only: running phase of the zigzag weave.
    var zigzagPhase: Double = 0

    /// Collision radius used by the scene's manual distance checks.
    let radius: CGFloat

    private let body: SKSpriteNode
    private let barFill: SKSpriteNode
    private let barWidth: CGFloat
    /// Standing tint for this kind (the hit-flash returns to it afterwards).
    private let tintColor: UIColor
    private let tintBlend: CGFloat
    private var shadowNode: SKSpriteNode!

    init(kind: Kind, hp: Double, speed: CGFloat) {
        self.kind = kind
        self.hp = hp
        self.maxHp = hp
        self.moveSpeed = speed
        self.state = (kind == .webber) ? .descending : .crawling

        // Per-kind parameters: sprite scale (of the ~86pt base width),
        // collision radius, bite, gems, tint, HP-bar width, scuttle tempo.
        let kindScale: CGFloat
        let scuttleDuration: Double
        switch kind {
        case .crawler:
            kindScale = 1.0
            radius = 34; biteDamage = 4; gemValue = 1
            tintColor = .white; tintBlend = 0
            barWidth = 48; scuttleDuration = 0.16
        case .speeder:
            kindScale = 0.8
            radius = 26; biteDamage = 3; gemValue = 1
            tintColor = .white; tintBlend = 0
            barWidth = 40; scuttleDuration = 0.09
        case .webber:
            kindScale = 1.05
            radius = 34; biteDamage = 4; gemValue = 2
            tintColor = UIColor(hex: 0xFFD9B0); tintBlend = 0.25
            barWidth = 48; scuttleDuration = 0.16
        case .tank:
            kindScale = 2.05
            radius = 58; biteDamage = 12; gemValue = 5
            tintColor = UIColor(hex: 0x9A8FA8); tintBlend = 0.35
            barWidth = 76; scuttleDuration = 0.26
        case .spitter:
            kindScale = 1.1
            radius = 38; biteDamage = 3; gemValue = 3
            tintColor = UIColor(hex: 0xCFFFC8); tintBlend = 0.25
            barWidth = 54; scuttleDuration = 0.18
        }
        // Body sprite. Its bottom (leg tips) sits at −radius from the node
        // origin, matching the v3 visual footprint.
        let displaySize: CGSize
        let bodyOffsetY: CGFloat
        if let tex = SpriteTex.texture("spider_red") {
            body = SKSpriteNode(texture: tex)
            let w = 86 * kindScale
            displaySize = CGSize(width: w, height: w * tex.size().height / tex.size().width)
            bodyOffsetY = displaySize.height / 2 - radius
        } else {
            body = SKSpriteNode(texture: TextureFactory.spiderBody(for: kind))
            switch kind {
            case .crawler: displaySize = CGSize(width: 92, height: 72)
            case .speeder: displaySize = CGSize(width: 68, height: 52)
            case .webber:  displaySize = CGSize(width: 94, height: 76)
            case .tank:    displaySize = CGSize(width: 150, height: 116)
            case .spitter: displaySize = CGSize(width: 106, height: 84)
            }
            bodyOffsetY = 0
        }
        body.size = displaySize
        body.position = CGPoint(x: 0, y: bodyOffsetY)
        body.zPosition = 2
        body.color = tintColor
        body.colorBlendFactor = tintBlend

        let barY = bodyOffsetY + displaySize.height / 2 + 12
        barFill = SKSpriteNode(color: UIColor(hex: 0xE5322D), size: CGSize(width: barWidth, height: 5))
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.position = CGPoint(x: -barWidth / 2, y: barY)
        barFill.zPosition = 6
        super.init()

        addChild(body)

        // Soft ground shadow at the sprite's leg line (the webber's stays
        // hidden until it lands — see setShadowVisible)
        let shadow = SKSpriteNode(texture: TextureFactory.softCircle())
        shadow.color = .black
        shadow.colorBlendFactor = 1.0
        shadow.size = CGSize(width: displaySize.width * 0.9, height: 14)
        shadow.position = CGPoint(x: 0, y: -radius + 5)
        shadow.alpha = 0.30
        shadow.zPosition = 0
        addChild(shadow)
        shadowNode = shadow
        if kind == .webber { shadow.isHidden = true }

        // Faint glow over the head/eye cluster (head is at the sprite's
        // left), breathing slowly
        let eyeGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: Palette.spiderEye, key: "spiderEye", size: 90))
        eyeGlow.size = CGSize(width: displaySize.width * 0.36, height: displaySize.width * 0.36)
        eyeGlow.position = CGPoint(x: -displaySize.width * 0.27, y: bodyOffsetY)
        eyeGlow.blendMode = .add
        eyeGlow.alpha = 0.35
        eyeGlow.zPosition = 3
        addChild(eyeGlow)
        let eyePulse = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.22, duration: 0.9),
            SKAction.fadeAlpha(to: 0.42, duration: 0.9)
        ])
        eyePulse.timingMode = .easeInEaseOut
        eyeGlow.run(SKAction.repeatForever(eyePulse))

        // Health bar, video style: white bar, red fill, thin dark border
        // (hidden while at full health)
        let barBG = SKShapeNode(rectOf: CGSize(width: barWidth + 4, height: 9), cornerRadius: 2)
        barBG.fillColor = .white
        barBG.strokeColor = UIColor(hex: 0x1A1A1A)
        barBG.lineWidth = 1
        barBG.position = CGPoint(x: 0, y: barY)
        barBG.zPosition = 5
        barBG.name = "barBG"
        addChild(barBG)
        addChild(barFill)
        barBG.isHidden = true
        barFill.isHidden = true

        // Scuttle: rapid small rotation oscillation + a y bob (the legs are
        // baked into the sprite, so the whole body sells the crawl).
        let scuttle = SKAction.sequence([
            SKAction.rotate(byAngle: 0.05, duration: scuttleDuration),
            SKAction.rotate(byAngle: -0.05, duration: scuttleDuration)
        ])
        body.run(SKAction.repeatForever(scuttle))
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 2.5, duration: scuttleDuration),
            SKAction.moveBy(x: 0, y: -2.5, duration: scuttleDuration)
        ])
        body.run(SKAction.repeatForever(bob))
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    /// Shows the ground shadow once a webber has landed.
    func setShadowVisible(_ visible: Bool) {
        shadowNode.isHidden = !visible
    }

    /// Applies damage, updates the health bar, flashes the body white.
    /// Returns true when the spider dies.
    @discardableResult
    func takeDamage(_ amount: Double) -> Bool {
        hp -= amount
        let fraction = max(0, hp / maxHp)
        barFill.size.width = barWidth * CGFloat(fraction)
        childNode(withName: "barBG")?.isHidden = fraction >= 1.0
        barFill.isHidden = fraction >= 1.0
        body.removeAction(forKey: "flash")
        let flash = SKAction.sequence([
            SKAction.colorize(with: .white, colorBlendFactor: 0.85, duration: 0.03),
            SKAction.colorize(with: tintColor, colorBlendFactor: tintBlend, duration: 0.13)
        ])
        body.run(flash, withKey: "flash")
        return hp <= 0
    }
}
