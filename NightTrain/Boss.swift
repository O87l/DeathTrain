import SpriteKit

/// The boss (v4 re-art): the spider-train monster from the video — a RED
/// loco body on long jointed spider legs with a huge white grinning face —
/// as one painted sprite (DESIGN-FROM-VIDEO.md). The sprite faces RIGHT,
/// and the boss sits on the LEFT chasing the train, so NO flip is needed.
/// It CHASES from behind: enters, hovers behind the wagon, lunges in to
/// bite; below 55% HP it also LEAPS ON TOP of the wagon (the climb attack).
/// Its HP bar floats ABOVE the monster (video style: white bar, red fill).
/// Movement is driven by GameScene, which reads/writes the state below.
/// Falls back to the procedural boss body if the sprite is missing.
final class BossNode: SKNode {

    /// Chase state machine, driven by GameScene.updateBoss.
    enum ChaseState { case entering, hovering, lunging, retreating }
    /// Climb-on-top attack state, driven by GameScene.updateBoss.
    enum ClimbState { case none, leapingUp, onTop, leapingBack, stunned }

    var hp: Double
    let maxHp: Double
    var moveSpeed: CGFloat = 26
    /// Collision radius for the scene's manual distance checks.
    let radius: CGFloat = 138
    /// X position where the boss stops advancing (legacy field; the chase
    /// state machine in GameScene now owns positioning).
    let stopX: CGFloat = 1075
    var minionTimer: Double = 0

    // MARK: Chase state (GameScene drives, BossNode stores)

    var chaseState: ChaseState = .entering
    /// Countdown to the next lunge while hovering.
    var lungeTimer: Double = 3.5
    /// Leftward shove from sustained player fire (≤ 0). GameScene recovers
    /// it toward 0 and adds it to the state machine's base position.
    var knockbackOffset: CGFloat = 0
    /// True below 35% HP: faster lunges, fiercer eye glow, faster sway.
    private(set) var enraged = false
    /// Damage dealt to the train when a lunge connects.
    let biteDamage: Double = 16

    // MARK: Climb-on-top state (GameScene drives, BossNode stores)

    var climbState: ClimbState = .none
    /// Seconds until the next climb attempt (reset to 9…12s after each).
    var climbCooldown: Double = 7
    /// Leap interpolation parameter 0…1 while leapingUp / leapingBack.
    var climbT: Double = 0
    var climbFrom = CGPoint.zero
    var climbTo = CGPoint.zero
    /// Time spent on top of the wagon (leaves on his own at 3.5s).
    var topTimer: Double = 0
    /// Damage accumulated while on top — knocked off at ≥ 120.
    var topDamageTaken: Double = 0
    /// Accumulator for the steady 8 dmg/s the climb deals to the train.
    var topDamageTick: Double = 0
    /// Stun countdown after being knocked off.
    var stunTimer: Double = 0

    /// The sprite rig: offset so the sprite's visual front (teeth) sits at
    /// +198 from the node origin — exactly where the v3 chase math expects
    /// the front — and its leg tips rest on the rail line at hover height.
    private let visual = SKNode()
    private let body: SKSpriteNode
    private var eyeGlow: SKSpriteNode!
    private let barFill: SKSpriteNode
    private let barWidth: CGFloat

    init(hp: Double) {
        self.hp = hp
        self.maxHp = hp
        if let tex = SpriteTex.texture("charles") {
            body = SKSpriteNode(texture: tex)
            body.size = CGSize(width: 600, height: 600 * tex.size().height / tex.size().width)
            // Front (face/teeth) at the canvas right edge: +0.494 × width
            // from the sprite centre. Offset the rig so that lands at +198.
            visual.position = CGPoint(x: 198 - 0.494 * body.size.width, y: 22)
        } else {
            body = SKSpriteNode(texture: TextureFactory.bossBody())
            body.size = CGSize(width: 400, height: 300)
            visual.position = .zero
        }
        body.zPosition = 2
        barWidth = body.size.width * 0.7
        barFill = SKSpriteNode(color: UIColor(hex: 0xE5322D),
                               size: CGSize(width: barWidth, height: 9))
        super.init()

        visual.addChild(body)
        addChild(visual)
        buildSteam()
        buildEyeGlow()
        buildHPBar()
        startLifeActions()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    // MARK: - Life motion (bob + tilt sway on the sprite rig)

    private func startLifeActions() {
        let dur = enraged ? 0.55 : 1.1
        visual.removeAction(forKey: "bob")
        visual.removeAction(forKey: "sway")
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 6, duration: dur),
            SKAction.moveBy(x: 0, y: -6, duration: dur)
        ])
        bob.timingMode = .easeInEaseOut
        visual.run(SKAction.repeatForever(bob), withKey: "bob")
        let sway = SKAction.sequence([
            SKAction.rotate(byAngle: 0.02, duration: dur * 1.4),
            SKAction.rotate(byAngle: -0.02, duration: dur * 1.4)
        ])
        sway.timingMode = .easeInEaseOut
        visual.run(SKAction.repeatForever(sway), withKey: "sway")
    }

    // MARK: - HP bar (above the boss — video style)

    private func buildHPBar() {
        let barY = visual.position.y + body.size.height / 2 + 16
        let bg = SKShapeNode(rectOf: CGSize(width: barWidth + 4, height: 15), cornerRadius: 3)
        bg.fillColor = .white
        bg.strokeColor = UIColor(hex: 0x1A1A1A)
        bg.lineWidth = 1.5
        bg.position = CGPoint(x: 0, y: barY)
        bg.zPosition = 20
        addChild(bg)
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.position = CGPoint(x: -barWidth / 2, y: barY)
        barFill.zPosition = 21
        addChild(barFill)
    }

    private func refreshHPBar() {
        barFill.size.width = barWidth * hpFraction
    }

    // MARK: - Dressing (children of the sprite rig, so they ride the bob)

    private func buildSteam() {
        // Dark smoke from the twin chimneys (sprite space: stacks near the
        // top-left of the body, ≈ x 0.125 of the width, tops at 0.99).
        let steam = SKEmitterNode()
        steam.position = CGPoint(x: -0.375 * body.size.width, y: 0.46 * body.size.height)
        steam.zPosition = 9
        steam.particleTexture = TextureFactory.softCircle()
        steam.particleColor = UIColor(hex: 0x2E3238)
        steam.particleColorBlendFactor = 1.0
        steam.particleBirthRate = 9
        steam.particleLifetime = 1.3
        steam.particleLifetimeRange = 0.4
        steam.particleSpeed = 55
        steam.particleSpeedRange = 20
        steam.emissionAngle = .pi / 2
        steam.emissionAngleRange = 0.3
        steam.particleScale = 0.4
        steam.particleScaleRange = 0.15
        steam.particleScaleSpeed = 0.5
        steam.particleAlpha = 0.55
        steam.particleAlphaSpeed = -0.4
        steam.xAcceleration = -40
        visual.addChild(steam)
    }

    /// A red glow over the white face (sprite space: face centroid ≈ x 0.865
    /// of the width, y 0.727 of the height). Dim while calm, flaring when
    /// the boss enrages below 35% HP.
    private func buildEyeGlow() {
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFF5040), key: "bossEye", size: 120))
        glow.size = CGSize(width: 170, height: 170)
        glow.position = CGPoint(x: 0.365 * body.size.width, y: 0.227 * body.size.height)
        glow.blendMode = .add
        glow.alpha = 0.20
        glow.zPosition = 5
        visual.addChild(glow)
        eyeGlow = glow
        let pulse = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.12, duration: 1.4),
            SKAction.fadeAlpha(to: 0.24, duration: 1.4)
        ])
        pulse.timingMode = .easeInEaseOut
        glow.run(SKAction.repeatForever(pulse), withKey: "eyePulse")
    }

    /// Enrage: the eye glow turns red and burns brighter, with a faster
    /// pulse, and the bob/sway speed up.
    func setEnraged() {
        guard !enraged else { return }
        enraged = true
        eyeGlow.removeAction(forKey: "eyePulse")
        eyeGlow.color = UIColor(hex: 0xFF3B30)
        eyeGlow.colorBlendFactor = 0.85
        let pulse = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.45, duration: 0.55),
            SKAction.fadeAlpha(to: 0.7, duration: 0.55)
        ])
        pulse.timingMode = .easeInEaseOut
        eyeGlow.run(SKAction.repeatForever(pulse), withKey: "eyePulse")
        startLifeActions()
    }

    /// Applies damage, updates the HP bar above the boss, and flashes the
    /// body white. Returns true when the boss dies.
    @discardableResult
    func takeDamage(_ amount: Double) -> Bool {
        hp -= amount
        refreshHPBar()
        body.removeAction(forKey: "flash")
        let flash = SKAction.sequence([
            SKAction.colorize(with: .white, colorBlendFactor: 0.8, duration: 0.03),
            SKAction.colorize(with: .white, colorBlendFactor: 0.0, duration: 0.14)
        ])
        body.run(flash, withKey: "flash")
        return hp <= 0
    }

    var hpFraction: CGFloat { CGFloat(max(0, hp / maxHp)) }
}
