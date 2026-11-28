import SpriteKit

/// A spider enemy. The body is one generated texture; the eight legs are shape
/// nodes that wiggle with looping rotation actions. A small health bar floats
/// above the body. Movement / biting / web-descent state is driven by GameScene.
final class SpiderNode: SKNode {

    enum Kind { case ground, web }
    enum State { case descending, falling, crawling, biting }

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

    /// Collision radius used by the scene's manual distance checks.
    let radius: CGFloat = 34

    private let body: SKSpriteNode
    private let barFill: SKSpriteNode
    private let barWidth: CGFloat = 48

    init(kind: Kind, hp: Double, speed: CGFloat) {
        self.kind = kind
        self.hp = hp
        self.maxHp = hp
        self.moveSpeed = speed
        self.state = (kind == .web) ? .descending : .crawling

        body = SKSpriteNode(texture: TextureFactory.spiderBody())
        body.size = CGSize(width: 92, height: 72)
        body.zPosition = 2
        barFill = SKSpriteNode(color: UIColor(hex: 0x7ED67E), size: CGSize(width: 48, height: 5))
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.position = CGPoint(x: -24, y: 52)
        barFill.zPosition = 6
        super.init()

        buildLegs()
        addChild(body)

        // Health bar (hidden while at full health)
        let barBG = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.55),
                                 size: CGSize(width: barWidth + 4, height: 8))
        barBG.position = CGPoint(x: 0, y: 52)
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

    private func buildLegs() {
        // Four legs per side in side view: two reach down to the ground,
        // two arc up behind. Each wiggles around its hip joint.
        let hips: [(CGFloat, Bool)] = [(-26, true), (-9, true), (9, true), (26, true),
                                       (-26, false), (-9, false), (9, false), (26, false)]
        for (index, hip) in hips.enumerated() {
            let (hipX, isGroundLeg) = hip
            let leg = SKNode()
            leg.position = CGPoint(x: hipX, y: isGroundLeg ? -6 : 8)
            leg.zPosition = 1
            let reach: CGFloat = hipX < 0 ? -1 : 1   // legs splay front/back
            let path = CGMutablePath()
            path.move(to: CGPoint.zero)
            if isGroundLeg {
                path.addLine(to: CGPoint(x: reach * 14, y: -22))
                path.addLine(to: CGPoint(x: reach * 26, y: -38))
            } else {
                path.addLine(to: CGPoint(x: reach * 12, y: 18))
                path.addLine(to: CGPoint(x: reach * 24, y: 26))
            }
            let shape = SKShapeNode(path: path)
            shape.strokeColor = Palette.spiderDark
            shape.lineWidth = 5
            shape.lineCap = .round
            shape.lineJoin = .round
            shape.fillColor = .clear
            leg.addChild(shape)
            addChild(leg)
            // Wiggle: alternating phase per leg, like a real crawl.
            let amp: CGFloat = index % 2 == 0 ? 0.16 : -0.16
            let dur = 0.14 + Double(index % 3) * 0.03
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
