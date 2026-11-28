import SpriteKit

/// The Death Spider boss: a giant spider fused with a locomotive boiler front.
/// Appears every 5th wave. Since v3 it CHASES the train from behind (left):
/// it enters flipped (face pointing right, toward the wagon's rear), hovers
/// behind the wagon, and lunges in to bite. Movement is driven by GameScene,
/// which reads/writes the chase state below.
final class BossNode: SKNode {

    /// Chase state machine, driven by GameScene.updateBoss.
    enum ChaseState { case entering, hovering, lunging, retreating }

    var hp: Double
    let maxHp: Double
    var moveSpeed: CGFloat = 26
    /// Collision radius for the scene's manual distance checks.
    let radius: CGFloat = 138
    /// X position where the boss stops advancing (legacy field; the chase
    /// state machine in GameScene now owns positioning).
    let stopX: CGFloat = 1075
    var minionTimer: Double = 0

    // MARK: Chase state (v3 — GameScene drives, BossNode stores)

    var chaseState: ChaseState = .entering
    /// Countdown to the next lunge while hovering.
    var lungeTimer: Double = 3.5
    /// Leftward shove from sustained player fire (≤ 0). GameScene recovers
    /// it toward 0 and adds it to the state machine's base position.
    var knockbackOffset: CGFloat = 0
    /// True below 35% HP: faster lunges, fiercer eye glow.
    private(set) var enraged = false
    /// Damage dealt to the train when a lunge connects.
    let biteDamage: Double = 16

    private let body: SKSpriteNode
    private var eyeGlow: SKSpriteNode!

    init(hp: Double) {
        self.hp = hp
        self.maxHp = hp
        body = SKSpriteNode(texture: TextureFactory.bossBody())
        body.size = CGSize(width: 400, height: 300)
        body.zPosition = 2
        super.init()

        buildLegs()
        addChild(body)
        buildLantern()
        buildSteam()
        buildEyeGlow()

        // Slow menacing bob
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 5, duration: 1.1),
            SKAction.moveBy(x: 0, y: -5, duration: 1.1)
        ])
        bob.timingMode = .easeInEaseOut
        body.run(SKAction.repeatForever(bob))
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    private func buildLegs() {
        // Eight big legs: four reach the ground, four arc upward.
        let hips: [(CGFloat, Bool)] = [(-120, true), (-45, true), (35, true), (110, true),
                                       (-120, false), (-45, false), (35, false), (110, false)]
        for (index, hip) in hips.enumerated() {
            let (hipX, isGroundLeg) = hip
            let leg = SKNode()
            leg.position = CGPoint(x: hipX, y: isGroundLeg ? -40 : 30)
            leg.zPosition = 1
            let reach: CGFloat = hipX < 0 ? -1 : 1
            // Two-segment METAL leg: thick iron upper, thinner lower, brass joint
            let knee: CGPoint
            let foot: CGPoint
            if isGroundLeg {
                knee = CGPoint(x: reach * 58, y: -62)
                foot = CGPoint(x: reach * 98, y: -128)
            } else {
                knee = CGPoint(x: reach * 48, y: 74)
                foot = CGPoint(x: reach * 82, y: 92)
            }
            let upperPath = CGMutablePath()
            upperPath.move(to: CGPoint.zero)
            upperPath.addLine(to: knee)
            let upper = SKShapeNode(path: upperPath)
            upper.strokeColor = Palette.ironDark
            upper.lineWidth = 13
            upper.lineCap = .round
            upper.fillColor = .clear
            leg.addChild(upper)
            let lowerPath = CGMutablePath()
            lowerPath.move(to: knee)
            lowerPath.addLine(to: foot)
            let lower = SKShapeNode(path: lowerPath)
            lower.strokeColor = Palette.spiderDark
            lower.lineWidth = 8
            lower.lineCap = .round
            lower.fillColor = .clear
            leg.addChild(lower)
            let joint = SKShapeNode(circleOfRadius: 7)
            joint.fillColor = Palette.brass
            joint.strokeColor = Palette.brassLight
            joint.lineWidth = 1.5
            joint.position = knee
            leg.addChild(joint)
            addChild(leg)
            let amp: CGFloat = index % 2 == 0 ? 0.07 : -0.07
            let wiggle = SKAction.sequence([
                SKAction.rotate(byAngle: amp, duration: 0.5),
                SKAction.rotate(byAngle: -amp, duration: 0.5)
            ])
            wiggle.timingMode = .easeInEaseOut
            leg.run(SKAction.repeatForever(wiggle))
        }
    }

    private func buildLantern() {
        // A sinister warm lantern hangs at the boiler front (left side of the body).
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFF9A3D), key: "boss"))
        glow.size = CGSize(width: 150, height: 150)
        glow.position = CGPoint(x: -178, y: 4)
        glow.blendMode = .add
        glow.zPosition = 6
        addChild(glow)
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.12, duration: 1.2),
            SKAction.scale(to: 0.93, duration: 1.2)
        ])
        pulse.timingMode = .easeInEaseOut
        glow.run(SKAction.repeatForever(pulse))
        let box = SKShapeNode(rectOf: CGSize(width: 20, height: 26), cornerRadius: 4)
        box.fillColor = UIColor(hex: 0xFFC46B)
        box.strokeColor = Palette.brass
        box.lineWidth = 2.5
        box.position = CGPoint(x: -178, y: 4)
        box.zPosition = 7
        addChild(box)
    }

    private func buildSteam() {
        // Black-ish steam from the boiler chimney (texture space: chimney near top-left of body)
        let steam = SKEmitterNode()
        steam.position = CGPoint(x: -78, y: 102)
        steam.zPosition = 9
        steam.particleTexture = TextureFactory.softCircle()
        steam.particleColor = UIColor(hex: 0x3E434E)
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
        addChild(steam)
    }

    /// A purple-red glow over the baked eye cluster (local coords match the
    /// unflipped texture; the node's xScale flip mirrors it to the front).
    /// Dim while calm, flaring when the boss enrages below 35% HP.
    private func buildEyeGlow() {
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xB26BFF), key: "bossEye", size: 120))
        glow.size = CGSize(width: 130, height: 130)
        glow.position = CGPoint(x: -102, y: 56)
        glow.blendMode = .add
        glow.alpha = 0.22
        glow.zPosition = 5
        addChild(glow)
        eyeGlow = glow
        let pulse = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.14, duration: 1.4),
            SKAction.fadeAlpha(to: 0.26, duration: 1.4)
        ])
        pulse.timingMode = .easeInEaseOut
        glow.run(SKAction.repeatForever(pulse), withKey: "eyePulse")
    }

    /// Enrage: the eye glow turns red and burns brighter, with a faster pulse.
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
    }

    /// Applies damage and flashes the body white. Returns true when the boss dies.
    @discardableResult
    func takeDamage(_ amount: Double) -> Bool {
        hp -= amount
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
