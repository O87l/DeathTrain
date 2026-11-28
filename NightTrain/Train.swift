import SpriteKit

/// The train: a dark-iron steam locomotive with brass details and a glowing
/// front lantern, pulling ONE long open wagon that carries the four heroes.
/// Built entirely from generated textures and shape nodes — no image assets.
///
/// Layout constants are in scene coordinates (the train node sits at 0,0):
/// rails at y≈176, wagon deck top at y=292, locomotive front at x≈770.
final class TrainNode: SKNode {

    // MARK: Layout (shared with GameScene)
    static let frontX: CGFloat = 770          // cowcatcher tip / where spiders stop to bite
    static let deckY: CGFloat = 292           // wagon floor the heroes stand on
    static let heroSlotsX: [CGFloat] = [180, 268, 356, 444] // left → right in the wagon
    static let chimneyPos = CGPoint(x: 715, y: 428)
    static let turretBasePos = CGPoint(x: 545, y: 416)

    private var wheels: [SKSpriteNode] = []
    private var lanternGlow: SKSpriteNode!
    private var flashOverlay: SKSpriteNode!

    // Turret (upgrade)
    private let turretGroup = SKNode()
    private let turretBarrel = SKNode()
    private let turretTip = SKNode()
    private(set) var turretOwned = false

    override init() {
        super.init()
        buildWagon()
        buildLocomotive()
        buildTurret()
        buildSteam()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    // MARK: - Wagon (behind the locomotive, carries the heroes)

    private func buildWagon() {
        let wagon = SKNode()
        wagon.zPosition = 0
        addChild(wagon)

        // Deck platform
        let deck = SKShapeNode(rectOf: CGSize(width: 400, height: 16), cornerRadius: 4)
        deck.fillColor = Palette.woodMid
        deck.strokeColor = Palette.woodDark
        deck.lineWidth = 2
        deck.position = CGPoint(x: 312, y: TrainNode.deckY - 8)
        wagon.addChild(deck)

        // Side panel with vertical planks + brass rivets
        let panel = SKShapeNode(rectOf: CGSize(width: 400, height: 46), cornerRadius: 5)
        panel.fillColor = UIColor(hex: 0x5D3D22)
        panel.strokeColor = Palette.woodDark
        panel.lineWidth = 2
        panel.position = CGPoint(x: 312, y: TrainNode.deckY - 39)
        wagon.addChild(panel)
        for i in 0..<8 {
            let plank = SKShapeNode(rectOf: CGSize(width: 2, height: 40))
            plank.fillColor = Palette.woodDark.withAlphaComponent(0.55)
            plank.strokeColor = .clear
            plank.position = CGPoint(x: 138 + CGFloat(i) * 50, y: TrainNode.deckY - 39)
            wagon.addChild(plank)
        }
        for i in 0..<9 {
            let rivet = SKShapeNode(circleOfRadius: 2.4)
            rivet.fillColor = Palette.brass
            rivet.strokeColor = .clear
            rivet.position = CGPoint(x: 122 + CGFloat(i) * 47.5, y: TrainNode.deckY - 22)
            wagon.addChild(rivet)
        }
        // End posts
        for px in [118, 506] as [CGFloat] {
            let post = SKShapeNode(rectOf: CGSize(width: 12, height: 58), cornerRadius: 3)
            post.fillColor = Palette.woodDark
            post.strokeColor = Palette.woodDark
            post.position = CGPoint(x: px, y: TrainNode.deckY - 32)
            wagon.addChild(post)
        }
        // Chassis + wheels
        let chassis = SKShapeNode(rectOf: CGSize(width: 380, height: 12), cornerRadius: 3)
        chassis.fillColor = Palette.ironDark
        chassis.strokeColor = Palette.ironDark
        chassis.position = CGPoint(x: 312, y: 224)
        wagon.addChild(chassis)
        addWheel(to: wagon, at: CGPoint(x: 180, y: 200), radius: 24)
        addWheel(to: wagon, at: CGPoint(x: 452, y: 200), radius: 24)
        // Coupling to the locomotive
        let coupling = SKShapeNode(rectOf: CGSize(width: 42, height: 8), cornerRadius: 3)
        coupling.fillColor = Palette.ironMid
        coupling.strokeColor = Palette.ironDark
        coupling.position = CGPoint(x: 530, y: 246)
        wagon.addChild(coupling)
    }

    // MARK: - Locomotive

    private func buildLocomotive() {
        let loco = SKNode()
        loco.zPosition = 1
        addChild(loco)

        // Boiler: horizontal iron cylinder with a vertical light gradient
        let boiler = SKShapeNode(rectOf: CGSize(width: 196, height: 108), cornerRadius: 50)
        boiler.fillColor = Palette.ironMid
        boiler.strokeColor = Palette.ironDark
        boiler.lineWidth = 3
        boiler.position = CGPoint(x: 656, y: 302)
        loco.addChild(boiler)
        let boilerShade = SKShapeNode(rectOf: CGSize(width: 196, height: 40), cornerRadius: 18)
        boilerShade.fillColor = UIColor.black.withAlphaComponent(0.22)
        boilerShade.strokeColor = .clear
        boilerShade.position = CGPoint(x: 656, y: 272)
        loco.addChild(boilerShade)
        let boilerShine = SKShapeNode(rectOf: CGSize(width: 170, height: 22), cornerRadius: 11)
        boilerShine.fillColor = UIColor.white.withAlphaComponent(0.13)
        boilerShine.strokeColor = .clear
        boilerShine.position = CGPoint(x: 656, y: 336)
        loco.addChild(boilerShine)
        // Brass boiler bands
        for bx in [592, 648, 704] as [CGFloat] {
            let band = SKShapeNode(rectOf: CGSize(width: 10, height: 104), cornerRadius: 3)
            band.fillColor = Palette.brass
            band.strokeColor = Palette.brassLight
            band.lineWidth = 1
            band.position = CGPoint(x: bx, y: 302)
            loco.addChild(band)
        }
        // Boiler front plate
        let frontPlate = SKShapeNode(circleOfRadius: 52)
        frontPlate.fillColor = Palette.ironDark
        frontPlate.strokeColor = Palette.brass
        frontPlate.lineWidth = 4
        frontPlate.position = CGPoint(x: 752, y: 302)
        loco.addChild(frontPlate)
        let frontBolt = SKShapeNode(circleOfRadius: 10)
        frontBolt.fillColor = Palette.brass
        frontBolt.strokeColor = .clear
        frontBolt.position = CGPoint(x: 752, y: 302)
        loco.addChild(frontBolt)

        // Cab
        let cab = SKShapeNode(rectOf: CGSize(width: 96, height: 158), cornerRadius: 8)
        cab.fillColor = UIColor(hex: 0x2C3038)
        cab.strokeColor = Palette.ironDark
        cab.lineWidth = 3
        cab.position = CGPoint(x: 548, y: 322)
        loco.addChild(cab)
        let cabRoof = SKShapeNode(rectOf: CGSize(width: 116, height: 14), cornerRadius: 6)
        cabRoof.fillColor = Palette.ironDark
        cabRoof.strokeColor = Palette.ironDark
        cabRoof.position = CGPoint(x: 548, y: 406)
        loco.addChild(cabRoof)
        // Cab window with warm light inside
        let window = SKShapeNode(rectOf: CGSize(width: 46, height: 52), cornerRadius: 8)
        window.fillColor = UIColor(hex: 0xFFC46B)
        window.strokeColor = Palette.brass
        window.lineWidth = 3
        window.position = CGPoint(x: 552, y: 348)
        loco.addChild(window)
        let windowGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFB84D), key: "warm"))
        windowGlow.size = CGSize(width: 120, height: 120)
        windowGlow.position = window.position
        windowGlow.blendMode = .add
        windowGlow.alpha = 0.35
        windowGlow.zPosition = -1
        loco.addChild(windowGlow)

        // Chimney + brass dome
        let chimney = SKShapeNode(rectOf: CGSize(width: 30, height: 52), cornerRadius: 4)
        chimney.fillColor = Palette.ironDark
        chimney.strokeColor = Palette.ironDark
        chimney.position = CGPoint(x: 715, y: 388)
        loco.addChild(chimney)
        let chimneyCap = SKShapeNode(rectOf: CGSize(width: 48, height: 14), cornerRadius: 5)
        chimneyCap.fillColor = Palette.ironDark
        chimneyCap.strokeColor = Palette.ironDark
        chimneyCap.position = CGPoint(x: 715, y: 416)
        loco.addChild(chimneyCap)
        let dome = SKShapeNode(circleOfRadius: 21)
        dome.fillColor = Palette.brass
        dome.strokeColor = Palette.brassLight
        dome.lineWidth = 2
        dome.position = CGPoint(x: 664, y: 366)
        loco.addChild(dome)
        // Bell
        let bell = SKShapeNode(circleOfRadius: 11)
        bell.fillColor = Palette.brassLight
        bell.strokeColor = Palette.brass
        bell.lineWidth = 1.5
        bell.position = CGPoint(x: 612, y: 372)
        loco.addChild(bell)

        // Running board + cowcatcher
        let board = SKShapeNode(rectOf: CGSize(width: 300, height: 12), cornerRadius: 3)
        board.fillColor = Palette.ironDark
        board.strokeColor = Palette.ironDark
        board.position = CGPoint(x: 640, y: 240)
        loco.addChild(board)
        let cowPath = CGMutablePath()
        cowPath.move(to: CGPoint(x: 742, y: 246))
        cowPath.addLine(to: CGPoint(x: 772, y: 186))
        cowPath.addLine(to: CGPoint(x: 742, y: 186))
        cowPath.closeSubpath()
        let cowcatcher = SKShapeNode(path: cowPath)
        cowcatcher.fillColor = Palette.ironMid
        cowcatcher.strokeColor = Palette.ironDark
        cowcatcher.lineWidth = 2
        loco.addChild(cowcatcher)

        // Wheels (big drive wheel + small front wheel)
        addWheel(to: loco, at: CGPoint(x: 636, y: 214), radius: 38)
        addWheel(to: loco, at: CGPoint(x: 730, y: 202), radius: 26)

        // --- Lantern at the front: warm radial glow + lantern body ---
        lanternGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        lanternGlow.size = CGSize(width: 190, height: 190)
        lanternGlow.position = CGPoint(x: 766, y: 330)
        lanternGlow.blendMode = .add
        lanternGlow.zPosition = 6
        loco.addChild(lanternGlow)
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.10, duration: 0.9),
            SKAction.scale(to: 0.94, duration: 0.9)
        ])
        pulse.timingMode = .easeInEaseOut
        lanternGlow.run(SKAction.repeatForever(pulse))
        let lanternArm = SKShapeNode(rectOf: CGSize(width: 26, height: 6), cornerRadius: 2)
        lanternArm.fillColor = Palette.ironDark
        lanternArm.strokeColor = Palette.ironDark
        lanternArm.position = CGPoint(x: 752, y: 344)
        loco.addChild(lanternArm)
        let lanternBox = SKShapeNode(rectOf: CGSize(width: 24, height: 30), cornerRadius: 5)
        lanternBox.fillColor = UIColor(hex: 0xFFD98A)
        lanternBox.strokeColor = Palette.brass
        lanternBox.lineWidth = 3
        lanternBox.position = CGPoint(x: 766, y: 330)
        lanternBox.zPosition = 7
        loco.addChild(lanternBox)
        // Warm pool of light on the ground ahead of the train
        let pool = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFB84D), key: "warm"))
        pool.size = CGSize(width: 320, height: 90)
        pool.position = CGPoint(x: 800, y: 182)
        pool.blendMode = .add
        pool.alpha = 0.30
        pool.zPosition = 0
        loco.addChild(pool)

        // Red flash overlay used for hit feedback (fades in/out)
        flashOverlay = SKSpriteNode(color: UIColor(hex: 0xFF3B30), size: CGSize(width: 700, height: 280))
        flashOverlay.position = CGPoint(x: 450, y: 300)
        flashOverlay.alpha = 0
        flashOverlay.zPosition = 8
        loco.addChild(flashOverlay)
    }

    private func addWheel(to parent: SKNode, at position: CGPoint, radius: CGFloat) {
        let wheel = SKSpriteNode(texture: TextureFactory.wheel())
        wheel.size = CGSize(width: radius * 2, height: radius * 2)
        wheel.position = position
        wheel.zPosition = 2
        parent.addChild(wheel)
        wheels.append(wheel)
    }

    // MARK: - Turret (upgrade, mounted on the cab roof)

    private func buildTurret() {
        turretGroup.position = TrainNode.turretBasePos
        turretGroup.zPosition = 5
        let base = SKShapeNode(circleOfRadius: 17)
        base.fillColor = Palette.ironMid
        base.strokeColor = Palette.brass
        base.lineWidth = 2
        turretGroup.addChild(base)
        let barrelShape = SKShapeNode(rectOf: CGSize(width: 52, height: 9), cornerRadius: 3)
        barrelShape.fillColor = Palette.ironDark
        barrelShape.strokeColor = Palette.ironDark
        barrelShape.position = CGPoint(x: 26, y: 3)
        turretBarrel.addChild(barrelShape)
        let muzzleBrake = SKShapeNode(rectOf: CGSize(width: 8, height: 13), cornerRadius: 2)
        muzzleBrake.fillColor = Palette.brass
        muzzleBrake.strokeColor = Palette.brass
        muzzleBrake.position = CGPoint(x: 50, y: 3)
        turretBarrel.addChild(muzzleBrake)
        turretTip.position = CGPoint(x: 56, y: 3)
        turretBarrel.addChild(turretTip)
        turretGroup.addChild(turretBarrel)
        turretGroup.isHidden = true
        addChild(turretGroup)
    }

    func setTurretOwned(_ owned: Bool) {
        turretOwned = owned
        turretGroup.isHidden = !owned
    }

    func aimTurret(angle: CGFloat) {
        turretBarrel.zRotation = min(1.0, max(-0.4, angle))
    }

    func turretMuzzlePosition(in scene: SKNode) -> CGPoint {
        turretTip.convert(CGPoint.zero, to: scene)
    }

    // MARK: - Steam

    private func buildSteam() {
        let steam = SKEmitterNode()
        steam.position = TrainNode.chimneyPos
        steam.zPosition = 9
        steam.particleTexture = TextureFactory.softCircle()
        steam.particleColor = UIColor(hex: 0xD8DEE6)
        steam.particleColorBlendFactor = 1.0
        steam.particleBirthRate = 13
        steam.particleLifetime = 1.5
        steam.particleLifetimeRange = 0.5
        steam.particleSpeed = 65
        steam.particleSpeedRange = 25
        steam.emissionAngle = .pi / 2
        steam.emissionAngleRange = 0.35
        steam.particleScale = 0.35
        steam.particleScaleRange = 0.15
        steam.particleScaleSpeed = 0.55
        steam.particleAlpha = 0.5
        steam.particleAlphaSpeed = -0.38
        steam.xAcceleration = -55   // puffs drift backwards as the train "moves"
        addChild(steam)
    }

    // MARK: - Per-frame

    /// Spin the wheels to match the scrolling world.
    func update(dt: CGFloat, worldSpeed: CGFloat) {
        for wheel in wheels {
            let radius = wheel.size.width / 2
            wheel.zRotation -= (worldSpeed / radius) * dt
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
