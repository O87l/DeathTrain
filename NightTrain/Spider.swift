import SpriteKit

/// A spider enemy. The body is one generated texture (a distinct drawing per
/// type); the eight legs are shape nodes that wiggle with looping rotation
/// actions. A small health bar floats above the body.
/// Movement / biting / web-descent / spitting state is driven by GameScene.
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

    init(kind: Kind, hp: Double, speed: CGFloat) {
        self.kind = kind
        self.hp = hp
        self.maxHp = hp
        self.moveSpeed = speed
        self.state = (kind == .webber) ? .descending : .crawling

        // Per-type build parameters: sprite size, collision radius, bite, gems,
        // leg proportions and wiggle tempo — each type reads differently.
        let bodySize: CGSize
        let legScale: CGFloat
        let legWidth: CGFloat
        let wiggleDuration: Double
        switch kind {
        case .crawler:
            bodySize = CGSize(width: 92, height: 72)
            radius = 34; biteDamage = 4; gemValue = 1
            legScale = 1.0; legWidth = 5; wiggleDuration = 0.16
            barWidth = 48
        case .speeder:
            bodySize = CGSize(width: 68, height: 52)
            radius = 26; biteDamage = 3; gemValue = 1
            legScale = 1.35; legWidth = 4; wiggleDuration = 0.09
            barWidth = 40
        case .webber:
            bodySize = CGSize(width: 94, height: 76)
            radius = 34; biteDamage = 4; gemValue = 2
            legScale = 1.0; legWidth = 5; wiggleDuration = 0.16
            barWidth = 48
        case .tank:
            bodySize = CGSize(width: 150, height: 116)
            radius = 58; biteDamage = 12; gemValue = 5
            legScale = 1.3; legWidth = 8; wiggleDuration = 0.26
            barWidth = 76
        case .spitter:
            bodySize = CGSize(width: 106, height: 84)
            radius = 38; biteDamage = 3; gemValue = 3
            legScale = 1.05; legWidth = 5; wiggleDuration = 0.18
            barWidth = 54
        }

        body = SKSpriteNode(texture: TextureFactory.spiderBody(for: kind))
        body.size = bodySize
        body.zPosition = 2
        let barY = bodySize.height / 2 + 16
        barFill = SKSpriteNode(color: UIColor(hex: 0x7ED67E), size: CGSize(width: barWidth, height: 5))
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.position = CGPoint(x: -barWidth / 2, y: barY)
        barFill.zPosition = 6
        super.init()

        buildLegs(bodyWidth: bodySize.width, legScale: legScale,
                  legWidth: legWidth, wiggleDuration: wiggleDuration)
        addChild(body)

        // Health bar (hidden while at full health)
        let barBG = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.55),
                                 size: CGSize(width: barWidth + 4, height: 8))
        barBG.position = CGPoint(x: 0, y: barY)
        barBG.zPosition = 5
        barBG.name = "barBG"
        addChild(barBG)
        addChild(barFill)
        barBG.isHidden = true
        barFill.isHidden = true

        // Gentle body bob while crawling
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 2.5, duration: 0.16),
            SKAction.moveBy(x: 0, y: -2.5, duration: 0.16)
        ])
        body.run(SKAction.repeatForever(bob))
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    private func buildLegs(bodyWidth: CGFloat, legScale: CGFloat,
                           legWidth: CGFloat, wiggleDuration: Double) {
        // Four legs per side in side view: two reach down to the ground,
        // two arc up behind. Each wiggles around its hip joint.
        let hipSpan = bodyWidth / 92.0   // hip offsets scale with the body sprite
        let hips: [(CGFloat, Bool)] = [(-26, true), (-9, true), (9, true), (26, true),
                                       (-26, false), (-9, false), (9, false), (26, false)]
        for (index, hip) in hips.enumerated() {
            let (hipX, isGroundLeg) = hip
            let leg = SKNode()
            leg.position = CGPoint(x: hipX * hipSpan, y: isGroundLeg ? -6 : 8)
            leg.zPosition = 1
            let reach: CGFloat = hipX < 0 ? -1 : 1   // legs splay front/back
            let path = CGMutablePath()
            path.move(to: CGPoint.zero)
            if isGroundLeg {
                path.addLine(to: CGPoint(x: reach * 14 * legScale, y: -22 * legScale))
                path.addLine(to: CGPoint(x: reach * 26 * legScale, y: -38 * legScale))
            } else {
                path.addLine(to: CGPoint(x: reach * 12 * legScale, y: 18 * legScale))
                path.addLine(to: CGPoint(x: reach * 24 * legScale, y: 26 * legScale))
            }
            let shape = SKShapeNode(path: path)
            shape.strokeColor = Palette.spiderDark
            shape.lineWidth = legWidth
            shape.lineCap = .round
            shape.lineJoin = .round
            shape.fillColor = .clear
            leg.addChild(shape)
            addChild(leg)
            // Wiggle: alternating phase per leg, like a real crawl.
            let amp: CGFloat = index % 2 == 0 ? 0.16 : -0.16
            let dur = wiggleDuration + Double(index % 3) * 0.03
            let wiggle = SKAction.sequence([
                SKAction.rotate(byAngle: amp, duration: dur),
                SKAction.rotate(byAngle: -amp, duration: dur)
            ])
            leg.run(SKAction.repeatForever(wiggle))
        }
    }

    /// Applies damage, updates the health bar, flashes the body.
    /// Returns true when the spider dies.
    @discardableResult
    func takeDamage(_ amount: Double) -> Bool {
        hp -= amount
        let fraction = max(0, hp / maxHp)
        barFill.size.width = barWidth * CGFloat(fraction)
        barFill.color = fraction > 0.5 ? UIColor(hex: 0x7ED67E)
                        : (fraction > 0.25 ? UIColor(hex: 0xFFC46B) : UIColor(hex: 0xFF6B5E))
        childNode(withName: "barBG")?.isHidden = fraction >= 1.0
        barFill.isHidden = fraction >= 1.0
        body.removeAction(forKey: "flash")
        let flash = SKAction.sequence([
            SKAction.colorize(with: UIColor(hex: 0xFF6B5E), colorBlendFactor: 0.65, duration: 0.04),
            SKAction.colorize(with: .white, colorBlendFactor: 0.0, duration: 0.12)
        ])
        body.run(flash, withKey: "flash")
        return hp <= 0
    }
}
