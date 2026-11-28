import SpriteKit

/// The Death Spider boss: a giant spider fused with a locomotive boiler front.
/// Appears every 5th wave. Advances from the right, stops at range, and keeps
/// spawning small spiders until killed. Movement/spawning are driven by GameScene.
final class BossNode: SKNode {

    var hp: Double
    let maxHp: Double
    var moveSpeed: CGFloat = 26
    /// Collision radius for the scene's manual distance checks.
    let radius: CGFloat = 138
    /// X position where the boss stops advancing.
    let stopX: CGFloat = 1075
    var minionTimer: Double = 0

    private let body: SKSpriteNode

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
            let path = CGMutablePath()
            path.move(to: CGPoint.zero)
            if isGroundLeg {
                path.addLine(to: CGPoint(x: reach * 55, y: -80))
                path.addLine(to: CGPoint(x: reach * 95, y: -128))
            } else {
                path.addLine(to: CGPoint(x: reach * 45, y: 60))
                path.addLine(to: CGPoint(x: reach * 80, y: 88))
            }
            let shape = SKShapeNode(path: path)
            shape.strokeColor = Palette.spiderDark
            shape.lineWidth = 13
            shape.lineCap = .round
            shape.lineJoin = .round
            shape.fillColor = .clear
            leg.addChild(shape)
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
        steam.particleColor = UIColor(hex: 0x8A8FA0)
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
        steam.particleAlpha = 0.45
        steam.particleAlphaSpeed = -0.4
        steam.xAcceleration = -40
        addChild(steam)
    }

    /// Applies damage and flashes the body. Returns true when the boss dies.
    @discardableResult
    func takeDamage(_ amount: Double) -> Bool {
        hp -= amount
        body.removeAction(forKey: "flash")
        let flash = SKAction.sequence([
            SKAction.colorize(with: UIColor(hex: 0xFF6B5E), colorBlendFactor: 0.5, duration: 0.04),
            SKAction.colorize(with: .white, colorBlendFactor: 0.0, duration: 0.14)
        ])
        body.run(flash, withKey: "flash")
        return hp <= 0
    }

    var hpFraction: CGFloat { CGFloat(max(0, hp / maxHp)) }
}
