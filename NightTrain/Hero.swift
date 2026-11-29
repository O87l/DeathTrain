import SpriteKit

/// One hooded hero standing on the wagon's flatbed (v4 re-art).
/// The hero is a painted sprite (per fur color) with the rifle baked in —
/// see DESIGN-FROM-VIDEO.md. The sprite aims RIGHT; aiming left mirrors the
/// whole rig. The node's origin is at the hero's FEET (deck level).
/// Falls back to the procedural hero texture if a sprite is missing.
final class HeroNode: SKNode {

    let fur: HeroColor
    let isPlayer: Bool

    private let body: SKSpriteNode
    /// Rig holding the sprite + muzzle: flipped for facing, tilted for aim.
    private let rig = SKNode()
    /// Posture wrapper around the rig: carries the prone rotation (v4.3)
    /// while the rig keeps its bob, aim lean and recoil.
    private let posture = SKNode()
    private let muzzleTip = SKNode()
    private var glint: SKSpriteNode!
    private var nameBackground: SKShapeNode?
    private var nameLabel: SKLabelNode?

    /// Heroes are ~104pt tall in the scene (v4 sprite scale).
    static let displayHeight: CGFloat = 104
    /// Display width from the sprite's aspect (canvas 1287×1288).
    static let displayWidth: CGFloat = displayHeight * 1287 / 1288

    /// Measured on the sprite: the rifle tip sits at the canvas right edge
    /// (x = +0.50 of the width from centre) on the barrel centerline,
    /// 0.589 of the height up from the feet (v4.2 Jolly hero, grey rifle).
    static let muzzleOffset = CGPoint(x: 0.50 * displayWidth, y: 0.589 * displayHeight)

    init(fur: HeroColor, isPlayer: Bool) {
        self.fur = fur
        self.isPlayer = isPlayer
        let tex = SpriteTex.texture(fur.spriteName) ?? TextureFactory.hero(fur: fur)
        body = SKSpriteNode(texture: tex)
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        // Keep the texture's own aspect at the display height.
        let aspect = tex.size().height > 0 ? tex.size().width / tex.size().height : 1
        body.size = CGSize(width: HeroNode.displayHeight * aspect, height: HeroNode.displayHeight)
        super.init()

        // Soft drop shadow on the wagon deck
        let shadow = SKSpriteNode(texture: TextureFactory.softCircle())
        shadow.color = .black
        shadow.colorBlendFactor = 1.0
        shadow.size = CGSize(width: 84, height: 15)
        shadow.position = CGPoint(x: 0, y: 3)
        shadow.alpha = 0.30
        shadow.zPosition = -1
        addChild(shadow)

        // Player marker: a gold ring at the player's feet.
        if isPlayer {
            let ring = SKShapeNode(ellipseOf: CGSize(width: 96, height: 22))
            ring.fillColor = .clear
            ring.strokeColor = UIColor(hex: 0xFFD34D)
            ring.lineWidth = 3
            ring.position = CGPoint(x: 0, y: 5)
            ring.zPosition = 0
            ring.alpha = 0.9
            addChild(ring)
        }

        rig.addChild(body)
        muzzleTip.position = HeroNode.muzzleOffset
        rig.addChild(muzzleTip)
        // Aim glint: a tiny spark that flashes at the muzzle on every shot
        let glintSprite = SKSpriteNode(texture: TextureFactory.spark())
        glintSprite.size = CGSize(width: 16, height: 16)
        glintSprite.blendMode = .add
        glintSprite.alpha = 0
        glintSprite.zPosition = 4
        muzzleTip.addChild(glintSprite)
        glint = glintSprite
        rig.zPosition = 2
        posture.addChild(rig)
        posture.zPosition = 2
        addChild(posture)

        startBobbing()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    /// Shows a small name tag floating above the hero (used for the player).
    /// It hangs off the hero node itself, so it never mirrors with the rig.
    func showName(_ name: String) {
        nameBackground?.removeFromParent()
        nameLabel?.removeFromParent()
        let label = UIBuilder.label(name, size: 15, color: .white)
        let width = label.frame.width + 20
        let background = SKShapeNode(rectOf: CGSize(width: width, height: 25), cornerRadius: 12)
        background.fillColor = UIColor.black.withAlphaComponent(0.45)
        background.strokeColor = UIColor.white.withAlphaComponent(0.28)
        background.lineWidth = 1
        background.position = CGPoint(x: 0, y: HeroNode.displayHeight + 16)
        background.zPosition = 8
        label.position = CGPoint(x: 0, y: HeroNode.displayHeight + 17)
        label.zPosition = 9
        addChild(background)
        addChild(label)
        nameBackground = background
        nameLabel = label
    }

    private func startBobbing() {
        let up = SKAction.moveBy(x: 0, y: 2.5, duration: 0.85)
        up.timingMode = .easeInEaseOut
        let down = SKAction.moveBy(x: 0, y: -2.5, duration: 0.85)
        down.timingMode = .easeInEaseOut
        rig.run(SKAction.repeatForever(SKAction.sequence([up, down])))
    }

    /// Which way the hero faces: +1 = right (sprite as drawn), -1 = left.
    private(set) var facing: CGFloat = 1
    /// The last world-space aim angle passed to `aim(angle:)`.
    private(set) var currentAim: CGFloat = 0

    /// Aim toward a scene-space angle (radians, 0 = +x). The sprite is
    /// mirrored when the target is on the left, and the whole rig leans
    /// toward the aim, clamped to ±0.20 rad (the baked rifle does the rest).
    func aim(angle: CGFloat) {
        currentAim = angle
        if cos(angle) < 0 {
            setFacing(-1)
            let lean = atan2(sin(angle - .pi), cos(angle - .pi))
            // Mirrored rig: a local rotation appears negated in world space.
            rig.zRotation = -min(0.20, max(-0.20, lean))
        } else {
            setFacing(1)
            rig.zRotation = min(0.20, max(-0.20, angle))
        }
    }

    private func setFacing(_ newFacing: CGFloat) {
        guard newFacing != facing else { return }
        facing = newFacing
        rig.xScale = newFacing
        if isProne { posture.zRotation = -1.22 * newFacing }
    }

    /// Lying flat on the deck — in the video's final battle the crew lies
    /// prone on the flatbed while the spider-train is on top of them (v4.3).
    private(set) var isProne = false
    func setProne(_ prone: Bool) {
        guard prone != isProne else { return }
        isProne = prone
        posture.removeAction(forKey: "prone")
        let action = SKAction.rotateToAngle(prone ? -1.22 * facing : 0,
                                            duration: 0.28, shortestUnitArc: true)
        action.timingMode = .easeOut
        posture.run(action, withKey: "prone")
    }

    /// Current aim angle of the rifle (world space).
    var aimAngle: CGFloat { currentAim }

    /// World (scene) position of the muzzle tip — bullets spawn here.
    func muzzlePosition(in scene: SKNode) -> CGPoint {
        muzzleTip.convert(CGPoint.zero, to: scene)
    }

    /// Small kick: the rig snaps back opposite the facing for a frame.
    func playRecoil() {
        rig.removeAction(forKey: "recoil")
        let kick = SKAction.sequence([
            SKAction.moveBy(x: -4 * facing, y: 0, duration: 0.035),
            SKAction.moveBy(x: 4 * facing, y: 0, duration: 0.09)
        ])
        rig.run(kick, withKey: "recoil")
        body.removeAction(forKey: "squash")
        let squash = SKAction.sequence([
            SKAction.scaleX(to: 0.96, y: 1.03, duration: 0.04),
            SKAction.scaleX(to: 1.0, y: 1.0, duration: 0.10)
        ])
        body.run(squash, withKey: "squash")
        glint.removeAllActions()
        glint.run(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.9, duration: 0.02),
            SKAction.fadeOut(withDuration: 0.09)
        ]))
    }
}
