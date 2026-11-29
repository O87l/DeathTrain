import SpriteKit

/// What the parallax scenery layers are drawn as. (v4: the world is always
/// the pine forest — the enum stays for the texture factory's sake.)
enum SceneryKind {
    case pines, mountains, deadTrees
}

/// Look parameters for the background. Stage 1 is the video's night forest
/// (DESIGN-FROM-VIDEO.md): dark navy sky, small white stars, NO moon,
/// near-black teal pine silhouettes, grey ballast, dark teal swamp strip.
/// Since v4.4 every stage has its OWN look (user's order: stages from
/// peanut.play's video worlds, each stage visually distinct) — palette,
/// silhouette kind (pines / mountains / dead trees), mist and the strip
/// below the track all come from here.
struct StageTheme {
    let skyTop: UIColor
    let skyMid: UIColor
    let skyBand: UIColor
    let skyHorizon: UIColor
    let farColor: UIColor
    let nearColor: UIColor
    let scenery: SceneryKind
    let mistColor: UIColor
    let mistAlpha: ClosedRange<CGFloat>
    let mistCount: Int
    let mistSpread: CGFloat
    let groundTop: UIColor
    let groundMid: UIColor
    let groundBottom: UIColor
    /// Silhouette color of the mid-depth scenery layer (between far and near).
    let midColor: UIColor
    /// Color of the strip below the track (swamp / lake / mire / ember bed / sea).
    let swampColor: UIColor

    static func theme(for stage: GameStage) -> StageTheme {
        switch stage {
        case .pineForest:
            // The video's night forest (ground truth, DESIGN-FROM-VIDEO.md).
            return StageTheme(
                skyTop: UIColor(hex: 0x060D1F), skyMid: UIColor(hex: 0x0A1A2E),
                skyBand: UIColor(hex: 0x0C1F33), skyHorizon: UIColor(hex: 0x0E2233),
                farColor: UIColor(hex: 0x0B1E2A), nearColor: UIColor(hex: 0x050D14),
                scenery: .pines,
                mistColor: UIColor(hex: 0xBFD0E8), mistAlpha: 0.05...0.11, mistCount: 6, mistSpread: 60,
                groundTop: UIColor(hex: 0x3A4149), groundMid: UIColor(hex: 0x23282E),
                groundBottom: UIColor(hex: 0x10151B),
                midColor: UIColor(hex: 0x081620),
                swampColor: UIColor(hex: 0x0B2B31))
        case .mistyMountains:
            // Cold blue-grey peaks, heavy drifting mist, icy lake strip.
            return StageTheme(
                skyTop: UIColor(hex: 0x0A1424), skyMid: UIColor(hex: 0x12233C),
                skyBand: UIColor(hex: 0x16293F), skyHorizon: UIColor(hex: 0x1B3049),
                farColor: UIColor(hex: 0x1A2E42), nearColor: UIColor(hex: 0x0A1826),
                scenery: .mountains,
                mistColor: UIColor(hex: 0xBFD0E8), mistAlpha: 0.10...0.20, mistCount: 10, mistSpread: 90,
                groundTop: UIColor(hex: 0x454B54), groundMid: UIColor(hex: 0x272C33),
                groundBottom: UIColor(hex: 0x12161C),
                midColor: UIColor(hex: 0x12222F),
                swampColor: UIColor(hex: 0x0D2233))
        case .hauntedHollow:
            // Deep violet-black hollow, twisted dead trees, thin violet mist.
            return StageTheme(
                skyTop: UIColor(hex: 0x0D0618), skyMid: UIColor(hex: 0x150A26),
                skyBand: UIColor(hex: 0x190D2E), skyHorizon: UIColor(hex: 0x1E1033),
                farColor: UIColor(hex: 0x180E28), nearColor: UIColor(hex: 0x070310),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xC9B8E8), mistAlpha: 0.04...0.09, mistCount: 5, mistSpread: 50,
                groundTop: UIColor(hex: 0x33262E), groundMid: UIColor(hex: 0x1F171F),
                groundBottom: UIColor(hex: 0x0D090E),
                midColor: UIColor(hex: 0x100818),
                swampColor: UIColor(hex: 0x160A24))
        case .backrooms:
            // peanut.play's Backrooms reels: sickly yellow maze world —
            // dark amber sky bands, olive-brown silhouettes, yellowed ground.
            return StageTheme(
                skyTop: UIColor(hex: 0x141003), skyMid: UIColor(hex: 0x1F1804),
                skyBand: UIColor(hex: 0x261E06), skyHorizon: UIColor(hex: 0x2E2308),
                farColor: UIColor(hex: 0x241B06), nearColor: UIColor(hex: 0x0B0702),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xE8D98A), mistAlpha: 0.04...0.08, mistCount: 4, mistSpread: 40,
                groundTop: UIColor(hex: 0x4A3D22), groundMid: UIColor(hex: 0x2C2413),
                groundBottom: UIColor(hex: 0x171106),
                midColor: UIColor(hex: 0x181204),
                swampColor: UIColor(hex: 0x241A05))
        case .trainEater:
            // peanut.play's Train Eater reels: a subway tunnel world —
            // blue-black rock walls (mountain silhouettes), concrete ground.
            return StageTheme(
                skyTop: UIColor(hex: 0x020507), skyMid: UIColor(hex: 0x050B10),
                skyBand: UIColor(hex: 0x071218), skyHorizon: UIColor(hex: 0x0A1A22),
                farColor: UIColor(hex: 0x0A161D), nearColor: UIColor(hex: 0x020608),
                scenery: .mountains,
                mistColor: UIColor(hex: 0x9FC4D8), mistAlpha: 0.03...0.07, mistCount: 4, mistSpread: 45,
                groundTop: UIColor(hex: 0x36393C), groundMid: UIColor(hex: 0x1E2124),
                groundBottom: UIColor(hex: 0x0C0E10),
                midColor: UIColor(hex: 0x060E13),
                swampColor: UIColor(hex: 0x04141C))
        case .monochrome:
            // peanut.play's MONOCHROME reels: a grey-black maze world —
            // near-zero color, black dead trees, pale grey mist.
            return StageTheme(
                skyTop: UIColor(hex: 0x050505), skyMid: UIColor(hex: 0x0A0A0A),
                skyBand: UIColor(hex: 0x0D0D0D), skyHorizon: UIColor(hex: 0x111111),
                farColor: UIColor(hex: 0x141414), nearColor: UIColor(hex: 0x030303),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xCCCCCC), mistAlpha: 0.05...0.10, mistCount: 6, mistSpread: 55,
                groundTop: UIColor(hex: 0x333333), groundMid: UIColor(hex: 0x1E1E1E),
                groundBottom: UIColor(hex: 0x0E0E0E),
                midColor: UIColor(hex: 0x0C0C0C),
                swampColor: UIColor(hex: 0x0A0A0A))
        case .doorsHotel:
            // peanut.play's DOORS reels: a haunted hotel — deep wine-red
            // darkness, gothic dead trees, dusty rose mist.
            return StageTheme(
                skyTop: UIColor(hex: 0x12060A), skyMid: UIColor(hex: 0x1D0A10),
                skyBand: UIColor(hex: 0x240C14), skyHorizon: UIColor(hex: 0x2B0F18),
                farColor: UIColor(hex: 0x22090F), nearColor: UIColor(hex: 0x090203),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xE8B8C4), mistAlpha: 0.04...0.08, mistCount: 5, mistSpread: 50,
                groundTop: UIColor(hex: 0x40302A), groundMid: UIColor(hex: 0x271B16),
                groundBottom: UIColor(hex: 0x130B09),
                midColor: UIColor(hex: 0x160509),
                swampColor: UIColor(hex: 0x1A050A))
        case .rainbowDungeon:
            // peanut.play's Rainbow Friends reels: a stone dungeon —
            // violet-blue depths, mountain-stone silhouettes.
            return StageTheme(
                skyTop: UIColor(hex: 0x0B0716), skyMid: UIColor(hex: 0x140C26),
                skyBand: UIColor(hex: 0x1A1132), skyHorizon: UIColor(hex: 0x20163C),
                farColor: UIColor(hex: 0x1B1233), nearColor: UIColor(hex: 0x07040F),
                scenery: .mountains,
                mistColor: UIColor(hex: 0xB8A8E8), mistAlpha: 0.05...0.10, mistCount: 6, mistSpread: 60,
                groundTop: UIColor(hex: 0x3A3548), groundMid: UIColor(hex: 0x232030),
                groundBottom: UIColor(hex: 0x100D18),
                midColor: UIColor(hex: 0x120B24),
                swampColor: UIColor(hex: 0x120A24))
        case .endlessStore:
            // peanut.play's SCP-3008 reels: an endless furniture store —
            // cold desaturated cyan-grey, pine rows like shelving aisles.
            return StageTheme(
                skyTop: UIColor(hex: 0x081014), skyMid: UIColor(hex: 0x0E1C22),
                skyBand: UIColor(hex: 0x12242A), skyHorizon: UIColor(hex: 0x162A30),
                farColor: UIColor(hex: 0x14242A), nearColor: UIColor(hex: 0x04090B),
                scenery: .pines,
                mistColor: UIColor(hex: 0xC4DEE2), mistAlpha: 0.05...0.09, mistCount: 5, mistSpread: 55,
                groundTop: UIColor(hex: 0x3C4245), groundMid: UIColor(hex: 0x242829),
                groundBottom: UIColor(hex: 0x111415),
                midColor: UIColor(hex: 0x0C1A1E),
                swampColor: UIColor(hex: 0x0A1E24))
        case .poppyFactory:
            // peanut.play's Poppy Playtime reels: a toy factory at night —
            // magenta-purple dark, twisted dead-tree silhouettes.
            return StageTheme(
                skyTop: UIColor(hex: 0x100614), skyMid: UIColor(hex: 0x1A0A24),
                skyBand: UIColor(hex: 0x220C30), skyHorizon: UIColor(hex: 0x2A1038),
                farColor: UIColor(hex: 0x200B2E), nearColor: UIColor(hex: 0x08030F),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xD8A8E8), mistAlpha: 0.04...0.09, mistCount: 6, mistSpread: 55,
                groundTop: UIColor(hex: 0x3A2A3E), groundMid: UIColor(hex: 0x231628),
                groundBottom: UIColor(hex: 0x110A14),
                midColor: UIColor(hex: 0x140722),
                swampColor: UIColor(hex: 0x180624))
        case .bridgeWorm:
            // peanut.play's Bridge Worm reels: murky green fields,
            // something long moving under the bridge.
            return StageTheme(
                skyTop: UIColor(hex: 0x0A1206), skyMid: UIColor(hex: 0x111C0A),
                skyBand: UIColor(hex: 0x16240E), skyHorizon: UIColor(hex: 0x1A2A12),
                farColor: UIColor(hex: 0x16240E), nearColor: UIColor(hex: 0x050A02),
                scenery: .pines,
                mistColor: UIColor(hex: 0xC8E2A8), mistAlpha: 0.04...0.09, mistCount: 5, mistSpread: 55,
                groundTop: UIColor(hex: 0x3A4030), groundMid: UIColor(hex: 0x23261C),
                groundBottom: UIColor(hex: 0x11130C),
                midColor: UIColor(hex: 0x0E1A08),
                swampColor: UIColor(hex: 0x14240A))
        case .obunga:
            // peanut.play's Obunga reels: a cold maze dark and a face
            // that should not be there.
            return StageTheme(
                skyTop: UIColor(hex: 0x07090E), skyMid: UIColor(hex: 0x0C1018),
                skyBand: UIColor(hex: 0x101624), skyHorizon: UIColor(hex: 0x141C2E),
                farColor: UIColor(hex: 0x121A28), nearColor: UIColor(hex: 0x030509),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xAEC4DE), mistAlpha: 0.05...0.10, mistCount: 6, mistSpread: 55,
                groundTop: UIColor(hex: 0x343A42), groundMid: UIColor(hex: 0x20242A),
                groundBottom: UIColor(hex: 0x0F1114),
                midColor: UIColor(hex: 0x0A111C),
                swampColor: UIColor(hex: 0x0A1420))
        case .banban:
            // peanut.play's Garten of Banban reels: the kindergarten
            // after closing — sickly mint-green dark.
            return StageTheme(
                skyTop: UIColor(hex: 0x06120E), skyMid: UIColor(hex: 0x0A1E16),
                skyBand: UIColor(hex: 0x0E281E), skyHorizon: UIColor(hex: 0x123024),
                farColor: UIColor(hex: 0x10301F), nearColor: UIColor(hex: 0x020A05),
                scenery: .pines,
                mistColor: UIColor(hex: 0xA8E8C8), mistAlpha: 0.04...0.08, mistCount: 5, mistSpread: 50,
                groundTop: UIColor(hex: 0x30423A), groundMid: UIColor(hex: 0x1C2A22),
                groundBottom: UIColor(hex: 0x0C130E),
                midColor: UIColor(hex: 0x081E13),
                swampColor: UIColor(hex: 0x0A2416))
        case .alphabetLore:
            // peanut.play's Alphabet Lore reels: deep indigo night
            // where the letters themselves hunt.
            return StageTheme(
                skyTop: UIColor(hex: 0x0A0616), skyMid: UIColor(hex: 0x120A26),
                skyBand: UIColor(hex: 0x180E32), skyHorizon: UIColor(hex: 0x1E123E),
                farColor: UIColor(hex: 0x1A1032), nearColor: UIColor(hex: 0x05030E),
                scenery: .mountains,
                mistColor: UIColor(hex: 0xC4B2F0), mistAlpha: 0.04...0.09, mistCount: 6, mistSpread: 55,
                groundTop: UIColor(hex: 0x38324A), groundMid: UIColor(hex: 0x221C30),
                groundBottom: UIColor(hex: 0x100C18),
                midColor: UIColor(hex: 0x110A22),
                swampColor: UIColor(hex: 0x140A28))
        case .windowMan:
            // peanut.play's Man from the Window reels: a quiet house
            // street at night, warm windows, cold fear.
            return StageTheme(
                skyTop: UIColor(hex: 0x0D0805), skyMid: UIColor(hex: 0x170E08),
                skyBand: UIColor(hex: 0x1E130A), skyHorizon: UIColor(hex: 0x26180D),
                farColor: UIColor(hex: 0x1E130A), nearColor: UIColor(hex: 0x060302),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xE8CCA8), mistAlpha: 0.03...0.07, mistCount: 5, mistSpread: 50,
                groundTop: UIColor(hex: 0x40342A), groundMid: UIColor(hex: 0x271D15),
                groundBottom: UIColor(hex: 0x120C08),
                midColor: UIColor(hex: 0x120B06),
                swampColor: UIColor(hex: 0x1C1006))
        case .infirmary:
            // peanut.play's infirmary reels: a hospital ward that
            // never sleeps — pale cyan dark, heavy mist.
            return StageTheme(
                skyTop: UIColor(hex: 0x080E10), skyMid: UIColor(hex: 0x0E1A1C),
                skyBand: UIColor(hex: 0x122426), skyHorizon: UIColor(hex: 0x162C2E),
                farColor: UIColor(hex: 0x14282A), nearColor: UIColor(hex: 0x040A0B),
                scenery: .pines,
                mistColor: UIColor(hex: 0xD2E8E6), mistAlpha: 0.06...0.11, mistCount: 6, mistSpread: 55,
                groundTop: UIColor(hex: 0x3A4242), groundMid: UIColor(hex: 0x232929),
                groundBottom: UIColor(hex: 0x101414),
                midColor: UIColor(hex: 0x0C1C1E),
                swampColor: UIColor(hex: 0x0C2022))
        case .shawarmaKiosk:
            // peanut.play's Scary Shawarma Kiosk reels: a night-street
            // kiosk glowing amber — open all night.
            return StageTheme(
                skyTop: UIColor(hex: 0x0E0703), skyMid: UIColor(hex: 0x1A0E05),
                skyBand: UIColor(hex: 0x241305), skyHorizon: UIColor(hex: 0x2C1807),
                farColor: UIColor(hex: 0x241305), nearColor: UIColor(hex: 0x070301),
                scenery: .deadTrees,
                mistColor: UIColor(hex: 0xF0C898), mistAlpha: 0.03...0.07, mistCount: 5, mistSpread: 50,
                groundTop: UIColor(hex: 0x42332A), groundMid: UIColor(hex: 0x291C14),
                groundBottom: UIColor(hex: 0x130B06),
                midColor: UIColor(hex: 0x160B03),
                swampColor: UIColor(hex: 0x201004))
        case .doorsArchives:
            // peanut.play's DOORS: THE ARCHIVES reels: the deepest
            // floor — black-gold archive dark. The finale.
            return StageTheme(
                skyTop: UIColor(hex: 0x060403), skyMid: UIColor(hex: 0x0C0806),
                skyBand: UIColor(hex: 0x120C08), skyHorizon: UIColor(hex: 0x18100A),
                farColor: UIColor(hex: 0x140E08), nearColor: UIColor(hex: 0x030202),
                scenery: .mountains,
                mistColor: UIColor(hex: 0xD8BC8A), mistAlpha: 0.04...0.08, mistCount: 6, mistSpread: 55,
                groundTop: UIColor(hex: 0x38302A), groundMid: UIColor(hex: 0x211B14),
                groundBottom: UIColor(hex: 0x0F0B07),
                midColor: UIColor(hex: 0x0C0805),
                swampColor: UIColor(hex: 0x120A04))
        }
    }
}

/// One trackside rock mound scrolling past with the world. About every
/// other rock carries a cluster of green gems on top: a hittable target
/// (HP 20) that GameScene tracks through `ParallaxBackground.rocks`.
final class RockProp {
    let node: SKSpriteNode
    /// The gem cluster node on the rock's top, nil once shattered (or for
    /// plain rocks, from the start).
    var gemCluster: SKNode?
    var hp: Double = 20
    init(node: SKSpriteNode) { self.node = node }
    var hasGems: Bool { gemCluster != nil }
}

/// Layered night background: gradient sky, twinkling stars, three depths of
/// pine silhouettes, drifting mist, the scrolling rail bed with a teal swamp
/// strip below it, and trackside rock props. Each layer moves at its own
/// speed to sell the train's motion.
final class ParallaxBackground: SKNode {

    static let groundHeight: CGFloat = 176

    let stage: GameStage
    let theme: StageTheme
    /// Options → Graphics = Low: fewer drifting mist layers.
    let lowGraphics: Bool

    private let sceneSize: CGSize
    private var starTiles: [SKSpriteNode] = []
    private var groundTiles: [SKSpriteNode] = []
    private var swampTiles: [SKSpriteNode] = []
    private var farLayer: [SKSpriteNode] = []
    private var midLayer: [SKSpriteNode] = []
    private var nearLayer: [SKSpriteNode] = []
    private var mists: [SKSpriteNode] = []
    /// Slow independent drifters: haze bands, ground fog, grass tufts, swamp streaks.
    private var drifters: [(node: SKSpriteNode, speed: CGFloat, span: CGFloat)] = []

    /// Trackside rocks currently on screen (scene coordinates — this node
    /// sits at the scene origin). GameScene hit-tests gem rocks against it.
    private(set) var rocks: [RockProp] = []
    private var rockTimer: CGFloat = 16
    private var rockCount = 0

    private let starSpeed: CGFloat = 5
    private let farSpeed: CGFloat = 26
    private let midSpeed: CGFloat = 45
    private let mistSpeed: CGFloat = 13
    private let nearSpeed: CGFloat = 72
    static let groundSpeed: CGFloat = 150

    init(size: CGSize, stage: GameStage, lowGraphics: Bool = false) {
        self.sceneSize = size
        self.stage = stage
        self.lowGraphics = lowGraphics
        self.theme = StageTheme.theme(for: stage)
        super.init()
        buildSky()
        buildStars()
        buildSceneryLayer(far: true)
        buildHaze()
        buildMidLayer()
        buildMist()
        buildSceneryLayer(far: false)
        buildGround()
        buildSwamp()
        buildGroundFog()
        buildForeground()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    private func buildSky() {
        let sky = SKSpriteNode(texture: TextureFactory.sky(
            size: sceneSize, top: theme.skyTop, mid: theme.skyMid,
            band: theme.skyBand, horizon: theme.skyHorizon, key: "s\(stage.rawValue)"))
        sky.size = sceneSize
        sky.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
        sky.zPosition = -100
        addChild(sky)
    }

    private func buildStars() {
        let tileW = sceneSize.width
        for i in 0..<2 {
            let tile = SKSpriteNode(texture: TextureFactory.starfield(size: CGSize(width: tileW, height: 420)))
            tile.size = CGSize(width: tileW, height: 420)
            tile.position = CGPoint(x: tileW / 2 + CGFloat(i) * tileW, y: sceneSize.height - 210)
            tile.zPosition = -90
            addChild(tile)
            starTiles.append(tile)
            // A few hero stars twinkle on top of the field
            if i == 0 {
                for (sx, sy, s) in [(CGFloat(240), CGFloat(668), CGFloat(9)),
                                    (CGFloat(880), CGFloat(700), CGFloat(7)),
                                    (CGFloat(560), CGFloat(640), CGFloat(6))] {
                    let star = SKSpriteNode(texture: TextureFactory.spark())
                    star.size = CGSize(width: s * 2, height: s * 2)
                    star.position = CGPoint(x: sx, y: sy)
                    star.zPosition = -89
                    star.alpha = 0.8
                    addChild(star)
                    let twinkle = SKAction.sequence([
                        SKAction.fadeAlpha(to: 0.25, duration: 1.3),
                        SKAction.fadeAlpha(to: 0.85, duration: 1.3)
                    ])
                    twinkle.timingMode = .easeInEaseOut
                    star.run(SKAction.repeatForever(twinkle))
                }
            }
        }
    }

    private func sceneryTexture(far: Bool) -> SKTexture {
        let color = far ? theme.farColor : theme.nearColor
        let key = "s\(stage.rawValue)-\(far ? "far" : "near")"
        switch theme.scenery {
        case .pines:     return TextureFactory.pine(color: color, key: key)
        case .mountains: return TextureFactory.mountain(color: color, key: key)
        case .deadTrees: return TextureFactory.deadTree(color: color, key: key)
        }
    }

    /// Width-to-height ratio of one scenery sprite, by silhouette kind.
    private var sceneryAspect: CGFloat {
        theme.scenery == .mountains ? 220.0 / 200.0 : 120.0 / 220.0
    }

    private func buildSceneryLayer(far: Bool) {
        let tex = sceneryTexture(far: far)
        let baseY = ParallaxBackground.groundHeight - (far ? 6 : 14)
        var x: CGFloat = -60
        while x < sceneSize.width + 160 {
            let sprite = SKSpriteNode(texture: tex)
            let h: CGFloat
            if theme.scenery == .mountains {
                h = far ? CGFloat.random(in: 90...140) : CGFloat.random(in: 130...190)
            } else {
                h = far ? CGFloat.random(in: 120...180) : CGFloat.random(in: 170...250)
            }
            sprite.size = CGSize(width: h * sceneryAspect, height: h)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position = CGPoint(x: x, y: baseY)
            sprite.zPosition = far ? -60 : -40
            addChild(sprite)
            if far { farLayer.append(sprite) } else { nearLayer.append(sprite) }
            x += scenerySpacing(far: far)
        }
    }

    /// Mid-depth pine layer, between the far and near silhouettes.
    private func buildMidLayer() {
        let key = "s\(stage.rawValue)-mid"
        let tex: SKTexture
        switch theme.scenery {
        case .pines:     tex = TextureFactory.pine(color: theme.midColor, key: key)
        case .mountains: tex = TextureFactory.mountain(color: theme.midColor, key: key)
        case .deadTrees: tex = TextureFactory.deadTree(color: theme.midColor, key: key)
        }
        var x: CGFloat = -60
        while x < sceneSize.width + 200 {
            let sprite = SKSpriteNode(texture: tex)
            let h = CGFloat.random(in: 140...205)
            sprite.size = CGSize(width: h * sceneryAspect, height: h)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position = CGPoint(x: x, y: ParallaxBackground.groundHeight - 10)
            sprite.zPosition = -50
            addChild(sprite)
            midLayer.append(sprite)
            x += CGFloat.random(in: 75...140)
        }
    }

    /// Translucent haze bands floating between the scenery depths.
    /// (Alpha slightly lower than v3, per the video's clearer night.)
    private func buildHaze() {
        let bands: [(y: CGFloat, z: CGFloat, alpha: CGFloat, speed: CGFloat)] = [
            (ParallaxBackground.groundHeight + 128, -65, 0.10, 19),
            (ParallaxBackground.groundHeight + 92, -55, 0.12, 33),
            (ParallaxBackground.groundHeight + 58, -45, 0.10, 55)
        ]
        for (i, band) in bands.enumerated() {
            for j in 0..<2 {
                let haze = SKSpriteNode(texture: TextureFactory.fogBank())
                haze.size = CGSize(width: 760, height: 96)
                haze.position = CGPoint(x: 380 + CGFloat(j) * 760 + CGFloat(i) * 130,
                                        y: band.y + CGFloat.random(in: -8...8))
                haze.alpha = band.alpha
                haze.zPosition = band.z
                haze.blendMode = .add
                addChild(haze)
                drifters.append((haze, band.speed, 1520))
            }
        }
    }

    private func scenerySpacing(far: Bool) -> CGFloat {
        if theme.scenery == .mountains {
            return far ? CGFloat.random(in: 30...70) : CGFloat.random(in: 40...90)
        }
        return far ? CGFloat.random(in: 55...120) : CGFloat.random(in: 90...170)
    }

    private func buildMist() {
        let count = lowGraphics ? max(2, theme.mistCount / 2) : theme.mistCount
        for i in 0..<count {
            let mist = SKSpriteNode(texture: TextureFactory.radialGlow(color: theme.mistColor, key: "mist", size: 300))
            mist.size = CGSize(width: CGFloat.random(in: 420...640), height: CGFloat.random(in: 60...100))
            mist.position = CGPoint(x: CGFloat(i) * 380 + CGFloat.random(in: 0...120),
                                    y: ParallaxBackground.groundHeight + CGFloat.random(in: 6...theme.mistSpread))
            mist.alpha = CGFloat.random(in: theme.mistAlpha)
            mist.zPosition = -50
            mist.blendMode = .add
            addChild(mist)
            mists.append(mist)
        }
    }

    private func buildGround() {
        let tileW: CGFloat = 256
        let count = Int(ceil(sceneSize.width / tileW)) + 2
        for i in 0..<count {
            let tile = SKSpriteNode(texture: TextureFactory.groundStrip(
                key: "s\(stage.rawValue)", top: theme.groundTop,
                mid: theme.groundMid, bottom: theme.groundBottom))
            tile.size = CGSize(width: tileW, height: ParallaxBackground.groundHeight)
            tile.anchorPoint = CGPoint(x: 0, y: 0)
            tile.position = CGPoint(x: CGFloat(i) * tileW, y: 0)
            tile.zPosition = -30
            addChild(tile)
            groundTiles.append(tile)
        }
    }

    /// The dark TEAL SWAMP strip below the track (video): a solid band over
    /// the lower ground, with lighter streak ellipses drifting on it.
    private func buildSwamp() {
        let tileW: CGFloat = 256
        let count = Int(ceil(sceneSize.width / tileW)) + 2
        for i in 0..<count {
            let tile = SKSpriteNode(color: theme.swampColor,
                                    size: CGSize(width: tileW, height: 56))
            tile.anchorPoint = CGPoint(x: 0, y: 0)
            tile.position = CGPoint(x: CGFloat(i) * tileW, y: 0)
            tile.zPosition = -29
            addChild(tile)
            swampTiles.append(tile)
        }
        let span = sceneSize.width + 500
        for i in 0..<6 {
            let streak = SKSpriteNode(texture: TextureFactory.softCircle())
            streak.color = UIColor(hex: 0x11404A)
            streak.colorBlendFactor = 1.0
            streak.size = CGSize(width: CGFloat.random(in: 120...240), height: CGFloat.random(in: 7...12))
            streak.position = CGPoint(x: span * CGFloat(i) / 6 + CGFloat.random(in: 0...120),
                                      y: CGFloat.random(in: 8...44))
            streak.alpha = 0.5
            streak.zPosition = -28
            addChild(streak)
            drifters.append((streak, ParallaxBackground.groundSpeed, span))
        }
    }

    /// Soft white-blue fog banks hugging the track, drifting with the world.
    private func buildGroundFog() {
        let count = lowGraphics ? 2 : 5
        let span = sceneSize.width + 500
        for i in 0..<count {
            let fog = SKSpriteNode(texture: TextureFactory.fogBank())
            fog.size = CGSize(width: CGFloat.random(in: 480...700),
                              height: CGFloat.random(in: 54...84))
            fog.position = CGPoint(x: span * CGFloat(i) / CGFloat(count) + CGFloat.random(in: 0...140),
                                   y: ParallaxBackground.groundHeight - CGFloat.random(in: 2...26))
            fog.alpha = CGFloat.random(in: 0.10...0.17)
            fog.zPosition = -24
            addChild(fog)
            drifters.append((fog, ParallaxBackground.groundSpeed * 0.94 + CGFloat.random(in: 0...8), span))
        }
    }

    /// Grass tufts along the bottom edge on the fastest layer.
    /// (Oversized foreground pines were removed in v2.2.1 — at 400pt+ they
    /// rendered as giant angular shards crossing the play area.)
    private func buildForeground() {
        let fgColor = UIColor(hex: 0x050D14)
        for i in 0..<7 {
            let tuft = SKSpriteNode(texture: TextureFactory.grassTuft(color: fgColor, key: "fg"))
            let w = CGFloat.random(in: 64...104)
            tuft.size = CGSize(width: w, height: w * (70.0 / 90.0))
            tuft.anchorPoint = CGPoint(x: 0.5, y: 0)
            tuft.position = CGPoint(x: CGFloat(i) * 205 + CGFloat.random(in: 0...60), y: 0)
            tuft.zPosition = -4
            addChild(tuft)
            drifters.append((tuft, ParallaxBackground.groundSpeed, 1435))
        }
    }

    // MARK: - Trackside rocks

    private func spawnRock() {
        let isGemRock = rockCount % 2 == 1   // about every other rock
        rockCount += 1
        let node: SKSpriteNode
        if let tex = SpriteTex.texture("rock") {
            node = SKSpriteNode(texture: tex)
            node.size = CGSize(width: 300, height: 300 * tex.size().height / tex.size().width)
        } else {
            node = SKSpriteNode(color: UIColor(hex: 0x565D66),
                                size: CGSize(width: 300, height: 210))
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        node.position = CGPoint(x: sceneSize.width + 220, y: ParallaxBackground.groundHeight)
        node.zPosition = -45
        addChild(node)
        let prop = RockProp(node: node)
        if isGemRock {
            // A cluster of green gems (total height ~64) on the rock's top.
            let cluster = SKNode()
            cluster.position = CGPoint(x: 0, y: node.size.height - 34)
            for (gx, gy) in [(CGFloat(-40), CGFloat(0)), (CGFloat(0), CGFloat(16)), (CGFloat(40), CGFloat(0))] {
                let gem = SKSpriteNode(texture: TextureFactory.gem())
                gem.size = CGSize(width: 36, height: 45)
                gem.position = CGPoint(x: gx, y: gy)
                cluster.addChild(gem)
            }
            node.addChild(cluster)
            prop.gemCluster = cluster
        }
        rocks.append(prop)
    }

    /// Shatters a gem rock's cluster (the rock itself stays as decor).
    /// Called by GameScene when the cluster's HP runs out.
    func shatterGemRock(_ prop: RockProp) {
        prop.gemCluster?.removeFromParent()
        prop.gemCluster = nil
    }

    private func updateRocks(dt: CGFloat) {
        rockTimer -= dt
        if rockTimer <= 0 {
            spawnRock()
            rockTimer = CGFloat.random(in: 25...40)
        }
        for prop in rocks {
            prop.node.position.x -= ParallaxBackground.groundSpeed * dt
        }
        rocks.removeAll { prop in
            if prop.node.position.x < -380 {
                prop.node.removeFromParent()
                return true
            }
            return false
        }
    }

    // MARK: - Per-frame

    func update(dt: CGFloat) {
        scrollTiles(starTiles, speed: starSpeed, dt: dt, tileWidth: sceneSize.width)
        scrollTiles(groundTiles, speed: ParallaxBackground.groundSpeed, dt: dt, tileWidth: 256)
        scrollTiles(swampTiles, speed: ParallaxBackground.groundSpeed, dt: dt, tileWidth: 256)
        scrollScenery(farLayer, speed: farSpeed, dt: dt) { self.scenerySpacing(far: true) }
        scrollScenery(midLayer, speed: midSpeed, dt: dt) { self.scenerySpacing(far: false) }
        scrollScenery(nearLayer, speed: nearSpeed, dt: dt) { self.scenerySpacing(far: false) }
        updateRocks(dt: dt)
        for drifter in drifters {
            drifter.node.position.x -= drifter.speed * dt
            if drifter.node.frame.maxX < -50 {
                drifter.node.position.x += drifter.span
            }
        }
        for (i, mist) in mists.enumerated() {
            mist.position.x -= (mistSpeed + CGFloat(i) * 3) * dt
            if mist.position.x + mist.size.width / 2 < -80 {
                mist.position.x = sceneSize.width + mist.size.width / 2 + 60
                mist.position.y = ParallaxBackground.groundHeight + CGFloat.random(in: 6...theme.mistSpread)
            }
        }
    }

    private func scrollTiles(_ tiles: [SKSpriteNode], speed: CGFloat, dt: CGFloat, tileWidth: CGFloat) {
        let total = tileWidth * CGFloat(tiles.count)
        for tile in tiles {
            tile.position.x -= speed * dt
            // Tiles are anchored differently (stars: center, ground: bottom-left);
            // normalize using the tile's frame.
            if tile.frame.maxX < 0 {
                tile.position.x += total
            }
        }
    }

    private func scrollScenery(_ sprites: [SKSpriteNode], speed: CGFloat, dt: CGFloat,
                               spacing: () -> CGFloat) {
        var maxX: CGFloat = 0
        for sprite in sprites { maxX = max(maxX, sprite.position.x) }
        for sprite in sprites {
            sprite.position.x -= speed * dt
            if sprite.position.x < -180 {
                maxX += spacing()
                sprite.position.x = maxX
            }
        }
    }
}
