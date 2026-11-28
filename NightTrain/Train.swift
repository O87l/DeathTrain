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
    private var fireboxGlow: SKSpriteNode!
    private var wagonLanternGlows: [SKSpriteNode] = []
    private var flickerTime: CGFloat = 0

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

        // Side panel: horizontal plank rows, each a slightly different wood
        // tone, split by dark seams with faint vertical joints + brass rivets
        let rowTones: [UInt32] = [0x5D3D22, 0x654628, 0x57391F, 0x604124]
        for row in 0..<4 {
            let plankRow = SKShapeNode(rectOf: CGSize(width: 400, height: 11.5), cornerRadius: 2)
            plankRow.fillColor = UIColor(hex: rowTones[row])
            plankRow.strokeColor = Palette.woodDark
            plankRow.lineWidth = 1
            plankRow.position = CGPoint(x: 312, y: TrainNode.deckY - 21.75 - CGFloat(row) * 11.5)
            wagon.addChild(plankRow)
        }
        for i in 0..<8 {
            let plank = SKShapeNode(rectOf: CGSize(width: 2, height: 40))
            plank.fillColor = Palette.woodDark.withAlphaComponent(0.30)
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

        // Cargo props at the back of the deck: a braced crate with a sack on top
        let crate = SKShapeNode(rectOf: CGSize(width: 34, height: 34), cornerRadius: 3)
        crate.fillColor = Palette.woodMid
        crate.strokeColor = Palette.woodDark
        crate.lineWidth = 2
        crate.position = CGPoint(x: 136, y: TrainNode.deckY + 17)
        crate.zPosition = 1
        wagon.addChild(crate)
        let bracePath = CGMutablePath()
        bracePath.move(to: CGPoint(x: -15, y: -15)); bracePath.addLine(to: CGPoint(x: 15, y: 15))
        bracePath.move(to: CGPoint(x: -15, y: 15)); bracePath.addLine(to: CGPoint(x: 15, y: -15))
        let brace = SKShapeNode(path: bracePath)
        brace.strokeColor = Palette.woodDark
        brace.lineWidth = 3
        brace.position = crate.position
        brace.zPosition = 1
        wagon.addChild(brace)
        let sack = SKShapeNode(ellipseOf: CGSize(width: 27, height: 21))
        sack.fillColor = UIColor(hex: 0x8A7350)
        sack.strokeColor = UIColor(hex: 0x6B5638)
        sack.lineWidth = 2
        sack.position = CGPoint(x: 136, y: TrainNode.deckY + 43)
        sack.zPosition = 1
        wagon.addChild(sack)
        let sackTie = SKShapeNode(rectOf: CGSize(width: 9, height: 6), cornerRadius: 2)
        sackTie.fillColor = UIColor(hex: 0x6B5638)
        sackTie.strokeColor = .clear
        sackTie.position = CGPoint(x: 136, y: TrainNode.deckY + 55)
        sackTie.zPosition = 1
        wagon.addChild(sackTie)

        // Hanging lanterns on the two end posts, with warm flickering glows
        for lx in [100, 524] as [CGFloat] {
            let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
            glow.size = CGSize(width: 88, height: 88)
            glow.position = CGPoint(x: lx, y: 282)
            glow.blendMode = .add
            glow.alpha = 0.30
            glow.zPosition = 3
            wagon.addChild(glow)
            wagonLanternGlows.append(glow)
            let arm = SKShapeNode(rectOf: CGSize(width: 16, height: 4), cornerRadius: 2)
            arm.fillColor = Palette.ironDark
            arm.strokeColor = Palette.ironDark
            arm.position = CGPoint(x: lx + (lx < 312 ? 9 : -9), y: 292)
            wagon.addChild(arm)
            let box = SKShapeNode(rectOf: CGSize(width: 13, height: 17), cornerRadius: 3)
            box.fillColor = UIColor(hex: 0xFFD98A)
            box.strokeColor = Palette.ironDark
            box.lineWidth = 2
            box.position = CGPoint(x: lx, y: 282)
            box.zPosition = 4
            wagon.addChild(box)
        }

        buildWagonRoof(wagon)
    }

    /// A canopy over the wagon (v3): a slightly arched dark roof panel on four
    /// slim posts at the wagon corners, with a small lantern hanging at its
    /// centre. The underside sits 140pt above the deck — clear of the heroes'
    /// heads — and the posts hug the wagon's front/back edges.
    private func buildWagonRoof(_ wagon: SKNode) {
        let deckTop = TrainNode.deckY
        let underside = deckTop + 140
        // Posts at the wagon's front/back edges (two visible per edge in side view)
        for px in [124, 500] as [CGFloat] {
            let post = SKShapeNode(rectOf: CGSize(width: 9, height: underside - deckTop), cornerRadius: 3)
            post.fillColor = Palette.ironDark
            post.strokeColor = Palette.ironDark
            post.position = CGPoint(x: px, y: (deckTop + underside) / 2)
            post.zPosition = 2
            wagon.addChild(post)
            let foot = SKShapeNode(rectOf: CGSize(width: 17, height: 6), cornerRadius: 2)
            foot.fillColor = Palette.ironDark
            foot.strokeColor = Palette.ironDark
            foot.position = CGPoint(x: px, y: deckTop + 3)
            foot.zPosition = 2
            wagon.addChild(foot)
        }
        // Arched roof panel, overhanging the wagon on both ends
        let roofPath = CGMutablePath()
        roofPath.move(to: CGPoint(x: 98, y: underside))
        roofPath.addLine(to: CGPoint(x: 98, y: underside + 9))
        roofPath.addQuadCurve(to: CGPoint(x: 526, y: underside + 9),
                              control: CGPoint(x: 312, y: underside + 34))
        roofPath.addLine(to: CGPoint(x: 526, y: underside))
        roofPath.addQuadCurve(to: CGPoint(x: 98, y: underside),
                              control: CGPoint(x: 312, y: underside + 11))
        let roof = SKShapeNode(path: roofPath)
        roof.fillColor = UIColor(hex: 0x1C1F24)
        roof.strokeColor = Palette.ironDark
        roof.lineWidth = 2
        roof.zPosition = 2
        wagon.addChild(roof)
        // Panel seams across the arch
        for sx in [205, 312, 419] as [CGFloat] {
            let seam = SKShapeNode(rectOf: CGSize(width: 2.5, height: 15), cornerRadius: 1)
            seam.fillColor = UIColor.black.withAlphaComponent(0.4)
            seam.strokeColor = .clear
            seam.position = CGPoint(x: sx, y: underside + 9)
            seam.zPosition = 2
            wagon.addChild(seam)
        }
        // Centre hanging lantern: short arm, small box, warm glow underneath
        let arm = SKShapeNode(rectOf: CGSize(width: 4, height: 9), cornerRadius: 2)
        arm.fillColor = Palette.ironDark
        arm.strokeColor = Palette.ironDark
        arm.position = CGPoint(x: 312, y: underside - 4)
        arm.zPosition = 2
        wagon.addChild(arm)
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        glow.size = CGSize(width: 124, height: 124)
        glow.position = CGPoint(x: 312, y: underside - 20)
        glow.blendMode = .add
        glow.alpha = 0.30
        glow.zPosition = 3
        wagon.addChild(glow)
        wagonLanternGlows.append(glow)
        let box = SKShapeNode(rectOf: CGSize(width: 12, height: 15), cornerRadius: 3)
        box.fillColor = UIColor(hex: 0xFFD98A)
        box.strokeColor = Palette.ironDark
        box.lineWidth = 2
        box.position = CGPoint(x: 312, y: underside - 13)
        box.zPosition = 4
        wagon.addChild(box)
    }

    // MARK: - Locomotive

    private func buildLocomotive() {
        let loco = SKNode()
        loco.zPosition = 1
        addChild(loco)

        // Boiler: pre-rendered iron cylinder — vertical gradient shading,
        // brass bands, rivets, panel seams and a pipe run baked into the texture
        let boiler = SKSpriteNode(texture: TextureFactory.trainBoiler())
        boiler.size = CGSize(width: 196, height: 108)
        boiler.position = CGPoint(x: 656, y: 302)
        loco.addChild(boiler)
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
        // Rivet dots down the cab edges
        for ry in stride(from: CGFloat(262), through: CGFloat(382), by: 20) {
            for rx in [506, 590] as [CGFloat] {
                let rivet = SKShapeNode(circleOfRadius: 2.2)
                rivet.fillColor = Palette.brass
                rivet.strokeColor = .clear
                rivet.position = CGPoint(x: rx, y: ry)
                loco.addChild(rivet)
            }
        }
        // Firebox window: orange firelight inside, flickering (see update)
        let window = SKShapeNode(rectOf: CGSize(width: 46, height: 52), cornerRadius: 8)
        window.fillColor = UIColor(hex: 0xFF8A3D)
        window.strokeColor = Palette.brass
        window.lineWidth = 3
        window.position = CGPoint(x: 552, y: 348)
        loco.addChild(window)
        let fireCore = SKShapeNode(rectOf: CGSize(width: 26, height: 30), cornerRadius: 6)
        fireCore.fillColor = UIColor(hex: 0xFFD98A)
        fireCore.strokeColor = .clear
        fireCore.position = window.position
        loco.addChild(fireCore)
        fireboxGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFF9A3D), key: "firebox"))
        fireboxGlow.size = CGSize(width: 130, height: 130)
        fireboxGlow.position = window.position
        fireboxGlow.blendMode = .add
        fireboxGlow.alpha = 0.35
        fireboxGlow.zPosition = -1
        loco.addChild(fireboxGlow)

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
        // Steam dome (brass, on a dark flange, with a small cap knob)
        let flange = SKShapeNode()
        flange.path = CGPath(ellipseIn: CGRect(x: 638, y: 345, width: 52, height: 11), transform: nil)
        flange.fillColor = Palette.ironDark
        flange.strokeColor = Palette.ironDark
        loco.addChild(flange)
        let dome = SKShapeNode(circleOfRadius: 24)
        dome.fillColor = Palette.brass
        dome.strokeColor = Palette.brassLight
        dome.lineWidth = 2
        dome.position = CGPoint(x: 664, y: 368)
        loco.addChild(dome)
        let domeCap = SKShapeNode(circleOfRadius: 5)
        domeCap.fillColor = Palette.brassLight
        domeCap.strokeColor = Palette.brass
        domeCap.lineWidth = 1
        domeCap.position = CGPoint(x: 664, y: 394)
        loco.addChild(domeCap)
        // Bell
        let bell = SKShapeNode(circleOfRadius: 11)
        bell.fillColor = Palette.brassLight
        bell.strokeColor = Palette.brass
        bell.lineWidth = 1.5
        bell.position = CGPoint(x: 612, y: 372)
        loco.addChild(bell)
        // Side pipe runs along the boiler: a brass line low, a copper line high
        for (py, ph, pc) in [(CGFloat(268), CGFloat(6), UIColor(hex: 0x9A6A44)),
                             (CGFloat(338), CGFloat(5), Palette.brass)] {
            let pipe = SKShapeNode(rectOf: CGSize(width: 100, height: ph), cornerRadius: ph / 2)
            pipe.fillColor = pc
            pipe.strokeColor = UIColor.black.withAlphaComponent(0.35)
            pipe.lineWidth = 1
            pipe.position = CGPoint(x: 650, y: py)
            pipe.zPosition = 1
            loco.addChild(pipe)
            for ex in [604, 696] as [CGFloat] {
                let elbow = SKShapeNode(rectOf: CGSize(width: 5, height: 12), cornerRadius: 2)
                elbow.fillColor = pc
                elbow.strokeColor = UIColor.black.withAlphaComponent(0.35)
                elbow.lineWidth = 1
                elbow.position = CGPoint(x: ex, y: py - 5)
                elbow.zPosition = 1
                loco.addChild(elbow)
            }
        }

        // Running board + cowcatcher
        let board = SKShapeNode(rectOf: CGSize(width: 300, height: 12), cornerRadius: 3)
        board.fillColor = Palette.ironDark
        board.strokeColor = Palette.ironDark
        board.position = CGPoint(x: 640, y: 240)
        loco.addChild(board)
        // Cowcatcher: a dark-iron wedge at the nose, with horizontal slats
        let cowPath = CGMutablePath()
        cowPath.move(to: CGPoint(x: 738, y: 250))
        cowPath.addLine(to: CGPoint(x: 776, y: 182))
        cowPath.addLine(to: CGPoint(x: 738, y: 182))
        cowPath.closeSubpath()
        let cowcatcher = SKShapeNode(path: cowPath)
        cowcatcher.fillColor = Palette.ironDark
        cowcatcher.strokeColor = Palette.ironMid
        cowcatcher.lineWidth = 2
        loco.addChild(cowcatcher)
        for sy in [200, 217, 234] as [CGFloat] {
            let edgeX = 776 - (sy - 182) * (38.0 / 68.0)
            let slatPath = CGMutablePath()
            slatPath.move(to: CGPoint(x: 741, y: sy))
            slatPath.addLine(to: CGPoint(x: edgeX - 3, y: sy))
            let slat = SKShapeNode(path: slatPath)
            slat.strokeColor = Palette.ironMid
            slat.lineWidth = 4
            loco.addChild(slat)
        }
        // Round brass number plate "13" on the cab side, under the window
        let plate = SKShapeNode(circleOfRadius: 17)
        plate.fillColor = Palette.brass
        plate.strokeColor = Palette.brassLight
        plate.lineWidth = 2
        plate.position = CGPoint(x: 552, y: 292)
        plate.zPosition = 2
        loco.addChild(plate)
        let plateInner = SKShapeNode(circleOfRadius: 13)
        plateInner.fillColor = Palette.ironDark
        plateInner.strokeColor = .clear
        plateInner.position = CGPoint(x: 552, y: 292)
        plateInner.zPosition = 2
        loco.addChild(plateInner)
        let plateLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        plateLabel.text = "13"
        plateLabel.fontSize = 15
        plateLabel.fontColor = Palette.brassLight
        plateLabel.horizontalAlignmentMode = .center
        plateLabel.verticalAlignmentMode = .center
        plateLabel.position = CGPoint(x: 552, y: 291)
        plateLabel.zPosition = 3
        loco.addChild(plateLabel)

        // Wheels (big drive wheel + small front wheel)
        addWheel(to: loco, at: CGPoint(x: 636, y: 214), radius: 38)
        addWheel(to: loco, at: CGPoint(x: 730, y: 202), radius: 26)

        // --- Lantern at the front: warm radial glow + lantern body ---
        lanternGlow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        lanternGlow.size = CGSize(width: 244, height: 244)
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
        // Bright hot core inside the lantern glass
        let lanternCore = SKShapeNode(circleOfRadius: 6)
        lanternCore.fillColor = .white
        lanternCore.strokeColor = .clear
        lanternCore.position = lanternBox.position
        lanternCore.zPosition = 8
        loco.addChild(lanternCore)
        // Light cone thrown ahead of the train, angled down toward the track
        let cone = SKSpriteNode(texture: TextureFactory.lightCone())
        cone.size = CGSize(width: 360, height: 200)
        cone.anchorPoint = CGPoint(x: 0, y: 0.5)
        cone.position = CGPoint(x: 774, y: 324)
        cone.zRotation = -0.10
        cone.blendMode = .add
        cone.alpha = 0.85
        cone.zPosition = 5
        loco.addChild(cone)
        // Warm pool of light on the ground ahead of the train
        let pool = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFB84D), key: "warm"))
        pool.size = CGSize(width: 490, height: 100)
        pool.position = CGPoint(x: 884, y: 180)
        pool.blendMode = .add
        pool.alpha = 0.38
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
        steam.particleColor = UIColor(hex: 0x878F99)
        steam.particleColorBlendFactor = 1.0
        steam.particleBirthRate = Effects.lowPower ? 9 : 17
        steam.particleLifetime = 1.5
        steam.particleLifetimeRange = 0.5
        steam.particleSpeed = 65
        steam.particleSpeedRange = 25
        steam.emissionAngle = .pi / 2
        steam.emissionAngleRange = 0.35
        steam.particleScale = 0.52
        steam.particleScaleRange = 0.15
        steam.particleScaleSpeed = 0.55
        steam.particleAlpha = 0.5
        steam.particleAlphaSpeed = -0.38
        steam.xAcceleration = -55   // puffs drift backwards as the train "moves"
        addChild(steam)
    }

    // MARK: - Per-frame

    /// Spin the wheels to match the scrolling world; flicker the firelight.
    func update(dt: CGFloat, worldSpeed: CGFloat) {
        for wheel in wheels {
            let radius = wheel.size.width / 2
            wheel.zRotation -= (worldSpeed / radius) * dt
        }
        flickerTime += dt
        if let glow = fireboxGlow {
            // Layered sines read as an irregular flame flicker
            glow.alpha = 0.32 + 0.07 * sin(flickerTime * 11)
                              + 0.05 * sin(flickerTime * 23 + 1.7)
                              + 0.03 * sin(flickerTime * 41 + 0.6)
            glow.setScale(1 + 0.05 * sin(flickerTime * 17 + 0.4))
        }
        for (i, lantern) in wagonLanternGlows.enumerated() {
            lantern.alpha = 0.30 + 0.06 * sin(flickerTime * 9 + CGFloat(i) * 2.1)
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
