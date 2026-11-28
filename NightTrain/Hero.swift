import SpriteKit

/// One fuzzy hero standing in the wagon. The body is a single generated texture
/// per fur color; the rifle is a separate group so it can aim and recoil.
final class HeroNode: SKNode {

    let fur: HeroColor
    let isPlayer: Bool

    private let body: SKSpriteNode
    private let gunGroup = SKNode()
    private let muzzleTip = SKNode()
    private var glint: SKSpriteNode!
    private var bobPhase: CGFloat = 0
    private var nameBackground: SKShapeNode?
    private var nameLabel: SKLabelNode?

    /// Heroes are ~120pt tall in the scene.
    static let displayHeight: CGFloat = 122

    init(fur: HeroColor, isPlayer: Bool) {
        self.fur = fur
        self.isPlayer = isPlayer
        let tex = TextureFactory.hero(fur: fur)
        body = SKSpriteNode(texture: tex)
        // Texture is 150x170pt; scale to the display height.
        let scale = HeroNode.displayHeight / 170.0
        body.size = CGSize(width: 150 * scale, height: HeroNode.displayHeight)
        super.init()

        addChild(body)

        // Soft drop shadow on the wagon deck
        let shadow = SKSpriteNode(texture: TextureFactory.softCircle())
        shadow.color = .black
        shadow.colorBlendFactor = 1.0
        shadow.size = CGSize(width: 84, height: 15)
        shadow.position = CGPoint(x: 0, y: -HeroNode.displayHeight / 2 + 3)
        shadow.alpha = 0.30
        shadow.zPosition = -1
        addChild(shadow)

        // --- Rifle (points +x by default): wood stock, longer metal barrel,
        // brass band, tiny rear sight, box magazine ---
        gunGroup.position = CGPoint(x: 26, y: -8)
        let stock = SKShapeNode(rectOf: CGSize(width: 30, height: 9), cornerRadius: 3)
        stock.fillColor = Palette.woodMid
        stock.strokeColor = Palette.woodDark
        stock.lineWidth = 1
        stock.position = CGPoint(x: 0, y: -2)
        stock.zRotation = -0.10
        gunGroup.addChild(stock)
        let barrel = SKShapeNode(rectOf: CGSize(width: 56, height: 5), cornerRadius: 2)
        barrel.fillColor = Palette.ironMid
        barrel.strokeColor = Palette.ironDark
        barrel.lineWidth = 1
        barrel.position = CGPoint(x: 39, y: 1)
        gunGroup.addChild(barrel)
        let magazine = SKShapeNode(rectOf: CGSize(width: 8, height: 13), cornerRadius: 2)
        magazine.fillColor = Palette.ironDark
        magazine.strokeColor = Palette.ironDark
        magazine.position = CGPoint(x: 30, y: -8)
        magazine.zRotation = -0.15
        gunGroup.addChild(magazine)
        let bandRing = SKShapeNode(rectOf: CGSize(width: 5, height: 7), cornerRadius: 1)
        bandRing.fillColor = Palette.brass
        bandRing.strokeColor = .clear
        bandRing.position = CGPoint(x: 22, y: 1)
        gunGroup.addChild(bandRing)
        let sight = SKShapeNode(rectOf: CGSize(width: 4, height: 7), cornerRadius: 1)
        sight.fillColor = Palette.ironDark
        sight.strokeColor = .clear
        sight.position = CGPoint(x: 58, y: 6)
        gunGroup.addChild(sight)
        let grip = SKShapeNode(rectOf: CGSize(width: 7, height: 12), cornerRadius: 2)
        grip.fillColor = Palette.woodDark
        grip.strokeColor = Palette.woodDark
        grip.position = CGPoint(x: 14, y: -7)
        gunGroup.addChild(grip)
        muzzleTip.position = CGPoint(x: 68, y: 1)
        gunGroup.addChild(muzzleTip)
        // Aim glint: a tiny spark that flashes at the muzzle on every shot
        let glintSprite = SKSpriteNode(texture: TextureFactory.spark())
        glintSprite.size = CGSize(width: 16, height: 16)
        glintSprite.blendMode = .add
        glintSprite.alpha = 0
        glintSprite.zPosition = 4
        muzzleTip.addChild(glintSprite)
        glint = glintSprite
        gunGroup.zPosition = 3
        addChild(gunGroup)

        startBobbing()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    /// Shows a small name tag floating above the hero (used for the player).
    func showName(_ name: String) {
        nameBackground?.removeFromParent()
        nameLabel?.removeFromParent()
        let label = UIBuilder.label(name, size: 15, color: .white)
        let width = label.frame.width + 20
        let background = SKShapeNode(rectOf: CGSize(width: width, height: 25), cornerRadius: 12)
        background.fillColor = UIColor.black.withAlphaComponent(0.45)
        background.strokeColor = UIColor.white.withAlphaComponent(0.28)
        background.lineWidth = 1
        background.position = CGPoint(x: 0, y: 84)
        background.zPosition = 8
        label.position = CGPoint(x: 0, y: 85)
        label.zPosition = 9
        addChild(background)
        addChild(label)
        nameBackground = background
        nameLabel = label
    }

    private func startBobbing() {
        bobPhase = CGFloat.random(in: 0...(2 * .pi))
        let up = SKAction.moveBy(x: 0, y: 3.5, duration: 0.85)
        up.timingMode = .easeInEaseOut
        let down = SKAction.moveBy(x: 0, y: -3.5, duration: 0.85)
        down.timingMode = .easeInEaseOut
        body.run(SKAction.repeatForever(SKAction.sequence([up, down])))
    }

    /// Which way the hero faces: +1 = right (default), -1 = left.
    /// Flips the body and gun together; the name tag and shadow stay unmirrored.
    private(set) var facing: CGFloat = 1

    /// Aim the rifle toward a scene-space angle (radians, 0 = +x). When the
    /// target is on the left, the hero turns around: body and gun mirror and
    /// the gun angle is mirrored with them, then clamped as usual so the gun
    /// never points backwards through the hero.
    func aim(angle: CGFloat) {
        if cos(angle) < 0 {
            setFacing(-1)
            gunGroup.zRotation = min(1.05, max(-0.55, .pi - angle))
        } else {
            setFacing(1)
            gunGroup.zRotation = min(1.05, max(-0.55, angle))
        }
    }

    private func setFacing(_ newFacing: CGFloat) {
        guard newFacing != facing else { return }
        facing = newFacing
        body.xScale = newFacing
        gunGroup.xScale = newFacing
    }

    /// Current aim angle of the rifle.
    var aimAngle: CGFloat { gunGroup.zRotation }

    /// World (scene) position of the muzzle tip — bullets spawn here.
    func muzzlePosition(in scene: SKNode) -> CGPoint {
        muzzleTip.convert(CGPoint.zero, to: scene)
    }

    /// Small kick: gun snaps back and the body squashes for a frame.
    /// Directions respect the current facing (the squash keeps the mirror).
    func playRecoil() {
        gunGroup.removeAction(forKey: "recoil")
        let kick = SKAction.sequence([
            SKAction.moveBy(x: -5 * facing, y: 0, duration: 0.035),
            SKAction.moveBy(x: 5 * facing, y: 0, duration: 0.09)
        ])
        gunGroup.run(kick, withKey: "recoil")
        body.removeAction(forKey: "squash")
        let squash = SKAction.sequence([
            SKAction.scaleX(to: 0.96 * facing, y: 1.03, duration: 0.04),
            SKAction.scaleX(to: 1.0 * facing, y: 1.0, duration: 0.10)
        ])
        body.run(squash, withKey: "squash")
        glint.removeAllActions()
        glint.run(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.9, duration: 0.02),
            SKAction.fadeOut(withDuration: 0.09)
        ]))
    }
}
