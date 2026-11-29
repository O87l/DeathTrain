import SpriteKit

/// The train (v4 re-art — DESIGN-FROM-VIDEO.md is the only design source):
/// a small YELLOW steam loco pulling a yellow carriage + brown open FLATBED
/// that carries the four heroes, with a dark-red MINE CART trailing behind.
/// After the station portal (wave 2) the loco becomes the dark ARMOURED form
/// with a big blue-grey TURRET on the flatbed's rear-left top.
/// Artwork is the painted sprites in `Sprites/`; every sprite use falls back
/// to a small procedural stand-in if the asset is missing.
///
/// Layout constants are in scene coordinates (the train node sits at 0,0):
/// rails at y≈176, wagon deck top at y=281, locomotive front at x≈770.
final class TrainNode: SKNode {

    // MARK: Layout (shared with GameScene)
    static let frontX: CGFloat = 770          // cowcatcher tip / where spiders stop to bite
    /// Wagon deck line. Measured on the wagon sprite: the cargo (sack/chest)
    /// rests at 0.581 of the sprite height from its bottom; the sprite is
    /// 370×180.3pt with its wheel bottoms on the rail line (y=176), so the
    /// deck sits at 176 + 0.581 × 180.3 ≈ 281.
    static let deckY: CGFloat = 281
    static let heroSlotsX: [CGFloat] = [180, 268, 356, 444] // left → right in the wagon
    /// Yellow loco chimney: the stack is at 0.78 of the sprite width from its
    /// left edge (sprite spans x 460…770) and its top at 0.862 of the height.
    static let chimneyPos = CGPoint(x: 702, y: 368)
    /// Turret mount: rear-left top of the open flatbed (on the deck).
    static let turretBasePos = CGPoint(x: 168, y: 284)

    // Sprite geometry (points)
    private static let railY: CGFloat = 176
    private static let yellowSize = CGSize(width: 310, height: 310 * 871 / 1234)
    private static let yellowCenter = CGPoint(x: frontX - yellowSize.width / 2,
                                              y: railY + yellowSize.height / 2)
    private static let armoredSize = CGSize(width: 380, height: 380 * 877 / 2160)
    private static let armoredCenter = CGPoint(x: frontX - armoredSize.width / 2,
                                               y: railY + armoredSize.height / 2)
    private static let wagonSize = CGSize(width: 370, height: 370 * 730 / 1498)

    private var locoGroup: SKNode!
    private var locoSprite: SKSpriteNode!
    private var lanternGlow: SKSpriteNode!
    private var lightCone: SKSpriteNode!
    private var flashOverlay: SKSpriteNode!
    private var fireboxGlow: SKSpriteNode!
    private var steamEmitter: SKEmitterNode!
    private var minecartNode: SKNode!
    private var wagonLanternGlows: [SKSpriteNode] = []
    private var flickerTime: CGFloat = 0
    private(set) var armoredForm = false

    // Turret (arrives with the armoured form — no longer a panel purchase)
    private let turretGroup = SKNode()
    private let turretPivot = SKNode()
    private let turretTip = SKNode()
    private(set) var turretOwned = false

    override init() {
        super.init()
        buildWagon()
        buildMinecart()
        buildLocomotive()
        buildTurret()
        buildSteam()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    // MARK: - Wagon (open flatbed behind the locomotive, carries the heroes)

    private func buildWagon() {
        let wagon = SKNode()
        wagon.zPosition = 0
        addChild(wagon)

        if let tex = SpriteTex.texture("wagon") {
            let sprite = SKSpriteNode(texture: tex)
            sprite.size = TrainNode.wagonSize
            // Sprite spans x 135…505; wheel bottoms on the rail line.
            sprite.position = CGPoint(x: 320, y: TrainNode.railY + TrainNode.wagonSize.height / 2)
            wagon.addChild(sprite)
        } else {
            // Procedural fallback: a simple plank deck on posts + wheels.
            let deck = SKShapeNode(rectOf: CGSize(width: 400, height: 16), cornerRadius: 4)
            deck.fillColor = Palette.woodMid
            deck.strokeColor = Palette.woodDark
            deck.lineWidth = 2
            deck.position = CGPoint(x: 312, y: TrainNode.deckY - 8)
            wagon.addChild(deck)
            let chassis = SKShapeNode(rectOf: CGSize(width: 380, height: 12), cornerRadius: 3)
            chassis.fillColor = Palette.ironDark
            chassis.strokeColor = Palette.ironDark
            chassis.position = CGPoint(x: 312, y: 224)
            wagon.addChild(chassis)
            for wx in [180, 452] as [CGFloat] {
                let wheel = SKShapeNode(circleOfRadius: 24)
                wheel.fillColor = Palette.ironDark
                wheel.strokeColor = Palette.ironMid
                wheel.lineWidth = 3
                wheel.position = CGPoint(x: wx, y: 200)
                wagon.addChild(wheel)
            }
        }

        // Lantern glow dots at the wagon's front/rear posts (flicker in update)
        for lx in [150, 498] as [CGFloat] {
            let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
            glow.size = CGSize(width: 74, height: 74)
            glow.position = CGPoint(x: lx, y: 318)
            glow.blendMode = .add
            glow.alpha = 0.28
            glow.zPosition = 3
            wagon.addChild(glow)
            wagonLanternGlows.append(glow)
            let box = SKShapeNode(rectOf: CGSize(width: 11, height: 15), cornerRadius: 3)
            box.fillColor = UIColor(hex: 0xFFD98A)
            box.strokeColor = Palette.ironDark
            box.lineWidth = 2
            box.position = CGPoint(x: lx, y: 318)
            box.zPosition = 4
            wagon.addChild(box)
        }
        // NOTE: no wagon roof in v4 — the video's battle flatbed is open.
    }

    // MARK: - Mine cart (trailing decoration)

    private func buildMinecart() {
        minecartNode = SKNode()
        minecartNode.zPosition = -1   // behind the wagon
        // Gap ~14 behind the wagon's rear edge (x=135): cart spans −9…121.
        minecartNode.position = CGPoint(x: 56, y: TrainNode.railY + 57)
        if let tex = SpriteTex.texture("minecart") {
            let sprite = SKSpriteNode(texture: tex)
            sprite.size = CGSize(width: 130, height: 130 * 1067 / 1217)
            minecartNode.addChild(sprite)
        } else {
            let bin = SKShapeNode(rectOf: CGSize(width: 110, height: 62), cornerRadius: 6)
            bin.fillColor = UIColor(hex: 0x5A2320)
            bin.strokeColor = Palette.ironDark
            bin.lineWidth = 2
            bin.position = CGPoint(x: 0, y: 16)
            minecartNode.addChild(bin)
        }
        addChild(minecartNode)
    }

    // MARK: - Locomotive

    private func buildLocomotive() {
        locoGroup = SKNode()
        locoGroup.zPosition = 1
        addChild(locoGroup)

        if let tex = SpriteTex.texture("loco_yellow") {
            locoSprite = SKSpriteNode(texture: tex)
            locoSprite.size = TrainNode.yellowSize
            locoSprite.position = TrainNode.yellowCenter
            locoGroup.addChild(locoSprite)
        } else {
            // Procedural fallback: the v3 boiler texture + a plain cab block.
            locoSprite = SKSpriteNode(texture: TextureFactory.trainBoiler())
            locoSprite.size = CGSize(width: 196, height: 108)
            locoSprite.position = CGPoint(x: 656, y: 302)
            locoGroup.addChild(locoSprite)
            let cab = SKShapeNode(rectOf: CGSize(width: 96, height: 158), cornerRadius: 8)
            cab.fillColor = UIColor(hex: 0x2C3038)
            cab.strokeColor = Palette.ironDark
            cab.lineWidth = 3
            cab.position = CGPoint(x: 548, y: 322)
            locoGroup.addChild(cab)
        }

        // Firebox glow at the cab window (yellow form: window at 0.16 of the
        // sprite width, 0.59 of its height; repositioned for the armoured form
        // in setArmoredForm).
        fireboxGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFF9A3D), key: "firebox"))
        fireboxGlow.size = CGSize(width: 120, height: 120)
        fireboxGlow.position = CGPoint(x: 510, y: 305)
        fireboxGlow.blendMode = .add
        fireboxGlow.alpha = 0.35
        fireboxGlow.zPosition = 2
        locoGroup.addChild(fireboxGlow)

        // --- Headlamp at the front-right edge (~55% of the loco's height):
        // warm radial glow + light cone + ground pool, all procedural. ---
        lanternGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        lanternGlow.size = CGSize(width: 230, height: 230)
        lanternGlow.position = CGPoint(x: 766, y: 296)
        lanternGlow.blendMode = .add
        lanternGlow.zPosition = 6
        locoGroup.addChild(lanternGlow)
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.10, duration: 0.9),
            SKAction.scale(to: 0.94, duration: 0.9)
        ])
        pulse.timingMode = .easeInEaseOut
        lanternGlow.run(SKAction.repeatForever(pulse))
        lightCone = SKSpriteNode(texture: TextureFactory.lightCone())
        lightCone.size = CGSize(width: 360, height: 200)
        lightCone.anchorPoint = CGPoint(x: 0, y: 0.5)
        lightCone.position = CGPoint(x: 774, y: 296)
        lightCone.zRotation = -0.10
        lightCone.blendMode = .add
        lightCone.alpha = 0.85
        lightCone.zPosition = 5
        locoGroup.addChild(lightCone)
        let pool = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFB84D), key: "warm"))
        pool.size = CGSize(width: 490, height: 100)
        pool.position = CGPoint(x: 884, y: 180)
        pool.blendMode = .add
        pool.alpha = 0.38
        pool.zPosition = 0
        locoGroup.addChild(pool)

        // Red flash overlay used for hit feedback (fades in/out)
        flashOverlay = SKSpriteNode(color: UIColor(hex: 0xFF3B30), size: CGSize(width: 780, height: 300))
        flashOverlay.position = CGPoint(x: 440, y: 290)
        flashOverlay.alpha = 0
        flashOverlay.zPosition = 8
        locoGroup.addChild(flashOverlay)
    }

    // MARK: - Armoured form (station portal upgrade)

    /// Swaps the yellow loco for the dark armoured loco (cyan flash + scale
    /// pop) and brings the turret online. Reversible for run restarts.
    func setArmoredForm(_ on: Bool) {
        armoredForm = on
        if on {
            if let tex = SpriteTex.texture("loco_armored") {
                locoSprite.texture = tex
                locoSprite.size = TrainNode.armoredSize
                locoSprite.position = TrainNode.armoredCenter
            }
            // Reposition the firelight/glows onto the armoured cab + nose.
            fireboxGlow.position = CGPoint(x: 484, y: 261)
            lanternGlow.position = CGPoint(x: 762, y: 253)
            lightCone.position = CGPoint(x: 774, y: 253)
            steamEmitter.position = CGPoint(x: 484, y: 338)
            // Cyan portal flash over the loco + a scale pop.
            let flash = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0x54E0FF), key: "cyan"))
            flash.size = CGSize(width: 560, height: 360)
            flash.position = CGPoint(x: 580, y: 270)
            flash.blendMode = .add
            flash.alpha = 0
            flash.zPosition = 9
            locoGroup.addChild(flash)
            flash.run(SKAction.sequence([
                SKAction.fadeAlpha(to: 0.85, duration: 0.12),
                SKAction.fadeAlpha(to: 0, duration: 0.55),
                SKAction.removeFromParent()
            ]))
            locoSprite.run(SKAction.sequence([
                SKAction.scale(to: 1.07, duration: 0.14),
                SKAction.scale(to: 1.0, duration: 0.22)
            ]))
            setTurretOwned(true)
        } else {
            if let tex = SpriteTex.texture("loco_yellow") {
                locoSprite.texture = tex
                locoSprite.size = TrainNode.yellowSize
                locoSprite.position = TrainNode.yellowCenter
            }
            fireboxGlow.position = CGPoint(x: 510, y: 305)
            lanternGlow.position = CGPoint(x: 766, y: 296)
            lightCone.position = CGPoint(x: 774, y: 296)
            steamEmitter.position = TrainNode.chimneyPos
            setTurretOwned(false)
        }
    }

    // MARK: - Turret (mounted on the flatbed's rear-left top, barrel LEFT)

    private func buildTurret() {
        turretGroup.position = TrainNode.turretBasePos
        turretGroup.zPosition = 5
        turretGroup.addChild(turretPivot)
        if let tex = SpriteTex.texture("turret") {
            let sprite = SKSpriteNode(texture: tex)
            // Barrel points LEFT as drawn; base sits on the deck line.
            sprite.size = CGSize(width: 150, height: 150 * 648 / 1420)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            turretPivot.addChild(sprite)
            // Muzzle: the sprite's left edge at the measured barrel
            // centerline, 0.57 of the sprite height from its bottom.
            turretTip.position = CGPoint(x: -75, y: 0.57 * sprite.size.height)
        } else {
            // Procedural fallback: iron base + a left-pointing barrel.
            let base = SKShapeNode(circleOfRadius: 15)
            base.fillColor = Palette.ironMid
            base.strokeColor = Palette.brass
            base.lineWidth = 2
            base.position = CGPoint(x: 0, y: 8)
            turretPivot.addChild(base)
            let barrelShape = SKShapeNode(rectOf: CGSize(width: 52, height: 9), cornerRadius: 3)
            barrelShape.fillColor = Palette.ironDark
            barrelShape.strokeColor = Palette.ironDark
            barrelShape.position = CGPoint(x: -26, y: 20)
            turretPivot.addChild(barrelShape)
            turretTip.position = CGPoint(x: -56, y: 20)
        }
        turretPivot.addChild(turretTip)
        turretGroup.isHidden = true
        addChild(turretGroup)
    }

    func setTurretOwned(_ owned: Bool) {
        turretOwned = owned
        turretGroup.isHidden = !owned
    }

    /// Aims the turret at a world-space angle. The barrel is drawn pointing
    /// LEFT (at the monster behind, as in the video); for targets ahead the
    /// pivot mirrors so the muzzle still leads the shot. Tilt is clamped to
    /// ±0.12 rad toward the target's height, per the video's stiff mount.
    func aimTurret(angle: CGFloat) {
        if cos(angle) < 0 {
            turretPivot.xScale = 1
            let wrapped = atan2(sin(angle - .pi), cos(angle - .pi))
            turretPivot.zRotation = min(0.12, max(-0.12, wrapped))
        } else {
            turretPivot.xScale = -1
            turretPivot.zRotation = min(0.12, max(-0.12, -angle))
        }
    }

    func turretMuzzlePosition(in scene: SKNode) -> CGPoint {
        turretTip.convert(CGPoint.zero, to: scene)
    }

    // MARK: - Steam

    private func buildSteam() {
        steamEmitter = SKEmitterNode()
        steamEmitter.position = TrainNode.chimneyPos
        steamEmitter.zPosition = 9
        steamEmitter.particleTexture = TextureFactory.softCircle()
        steamEmitter.particleColor = UIColor(hex: 0x878F99)
        steamEmitter.particleColorBlendFactor = 1.0
        steamEmitter.particleBirthRate = Effects.lowPower ? 9 : 17
        steamEmitter.particleLifetime = 1.5
        steamEmitter.particleLifetimeRange = 0.5
        steamEmitter.particleSpeed = 65
        steamEmitter.particleSpeedRange = 25
        steamEmitter.emissionAngle = .pi / 2
        steamEmitter.emissionAngleRange = 0.35
        steamEmitter.particleScale = 0.52
        steamEmitter.particleScaleRange = 0.15
        steamEmitter.particleScaleSpeed = 0.55
        steamEmitter.particleAlpha = 0.5
        steamEmitter.particleAlphaSpeed = -0.38
        steamEmitter.xAcceleration = -55   // puffs drift backwards as the train "moves"
        addChild(steamEmitter)
    }

    // MARK: - Per-frame

    /// Gentle bob for the loco + mine cart; flicker the firelight + lanterns.
    /// (The sprites' wheels are baked, so there is nothing to spin.)
    func update(dt: CGFloat, worldSpeed: CGFloat) {
        flickerTime += dt
        locoGroup.position.y = 1.3 * sin(flickerTime * 2.1)
        minecartNode.position.y = TrainNode.railY + 57 + 2.0 * sin(flickerTime * 2.1 + 1.3)
        if let glow = fireboxGlow {
            // Layered sines read as an irregular flame flicker
            glow.alpha = 0.32 + 0.07 * sin(flickerTime * 11)
                              + 0.05 * sin(flickerTime * 23 + 1.7)
                              + 0.03 * sin(flickerTime * 41 + 0.6)
            glow.setScale(1 + 0.05 * sin(flickerTime * 17 + 0.4))
        }
        for (i, lantern) in wagonLanternGlows.enumerated() {
            lantern.alpha = 0.28 + 0.06 * sin(flickerTime * 9 + CGFloat(i) * 2.1)
                                 + 0.03 * sin(flickerTime * 27 + CGFloat(i))
        }
    }

    /// Brief red flash + shudder when a spider bites the train.
    func playHitFeedback() {
        flashOverlay.removeAllActions()
        flashOverlay.run(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.16, duration: 0.05),
            SKAction.fadeAlpha(to: 0, duration: 0.22)
        ]))
    }
}
