import SpriteKit

/// What the two parallax scenery layers are drawn as.
enum SceneryKind {
    case pines, mountains, deadTrees
}

/// All per-stage look parameters: sky gradient, scenery silhouette colors,
/// moon size/tint, mist density and the rail-bed ballast colors.
struct StageTheme {
    let skyTop: UIColor
    let skyMid: UIColor
    let skyBand: UIColor
    let skyHorizon: UIColor
    let farColor: UIColor
    let nearColor: UIColor
    let scenery: SceneryKind
    let moonScale: CGFloat
    let moonTint: UIColor
    let mistColor: UIColor
    let mistAlpha: ClosedRange<CGFloat>
    let mistCount: Int
    let mistSpread: CGFloat
    let groundTop: UIColor
    let groundMid: UIColor
    let groundBottom: UIColor
    /// Silhouette color of the mid-depth scenery layer (between far and near).
    let midColor: UIColor
    /// Silhouette color of the distant mountain ridge (stages 1–2 only).
    let ridgeColor: UIColor

    static func theme(for stage: GameStage) -> StageTheme {
        switch stage {
        case .pineForest:
            // Rich deep teal-blue night: #0B2239 sky deepening to a teal horizon
            return StageTheme(
                skyTop: UIColor(hex: 0x081C30), skyMid: UIColor(hex: 0x0B2239),
                skyBand: UIColor(hex: 0x1D4E5F), skyHorizon: UIColor(hex: 0x2E6B7A),
                farColor: UIColor(hex: 0x14324A), nearColor: UIColor(hex: 0x0A1E30),
                scenery: .pines, moonScale: 1.0, moonTint: UIColor(hex: 0xF5EFD8),
                mistColor: UIColor(hex: 0xBFD0E8), mistAlpha: 0.05...0.11, mistCount: 4, mistSpread: 54,
                groundTop: UIColor(hex: 0x24333D), groundMid: UIColor(hex: 0x111A20),
                groundBottom: UIColor(hex: 0x080F13),
                midColor: UIColor(hex: 0x0F2740), ridgeColor: UIColor(hex: 0x1A3D5C))
        case .mistyMountains:
            // Purple dusk graded toward teal so the world stays one family
            return StageTheme(
                skyTop: UIColor(hex: 0x101A38), skyMid: UIColor(hex: 0x1E3A55),
                skyBand: UIColor(hex: 0x2C5A6E), skyHorizon: UIColor(hex: 0x48707E),
                farColor: UIColor(hex: 0x1D3249), nearColor: UIColor(hex: 0x0E1D2E),
                scenery: .mountains, moonScale: 1.1, moonTint: UIColor(hex: 0xEDE6F5),
                mistColor: UIColor(hex: 0xCFC4E4), mistAlpha: 0.10...0.20, mistCount: 6, mistSpread: 64,
                groundTop: UIColor(hex: 0x2A3038), groundMid: UIColor(hex: 0x171C24),
                groundBottom: UIColor(hex: 0x0B0F14),
                midColor: UIColor(hex: 0x16283E), ridgeColor: UIColor(hex: 0x27455F))
        case .hauntedHollow:
            // Sickly teal-green, the darkest of the three
            return StageTheme(
                skyTop: UIColor(hex: 0x06222B), skyMid: UIColor(hex: 0x0C3644),
                skyBand: UIColor(hex: 0x155263), skyHorizon: UIColor(hex: 0x1E6B5F),
                farColor: UIColor(hex: 0x0E3038), nearColor: UIColor(hex: 0x061A20),
                scenery: .deadTrees, moonScale: 1.5, moonTint: UIColor(hex: 0xDFF5D8),
                mistColor: UIColor(hex: 0xBFE8D8), mistAlpha: 0.10...0.22, mistCount: 7, mistSpread: 84,
                groundTop: UIColor(hex: 0x20302C), groundMid: UIColor(hex: 0x111C18),
                groundBottom: UIColor(hex: 0x060C0A),
                midColor: UIColor(hex: 0x0A2830), ridgeColor: UIColor(hex: 0x123A42))
        }
    }
}

/// Layered night background: gradient sky, twinkling stars, a glowing moon,
/// two depths of scenery silhouettes, drifting mist, and the scrolling rail bed.
/// Each layer moves at its own speed to sell the train's motion.
/// The look is fully parameterized by the active stage's theme.
final class ParallaxBackground: SKNode {

    static let groundHeight: CGFloat = 176

    let stage: GameStage
    let theme: StageTheme
    /// Options → Graphics = Low: fewer drifting mist layers.
    let lowGraphics: Bool

    private let sceneSize: CGSize
    private var starTiles: [SKSpriteNode] = []
    private var groundTiles: [SKSpriteNode] = []
    private var ridgeLayer: [SKSpriteNode] = []
    private var farLayer: [SKSpriteNode] = []
    private var midLayer: [SKSpriteNode] = []
    private var nearLayer: [SKSpriteNode] = []
    private var mists: [SKSpriteNode] = []
    /// Slow independent drifters: haze bands, ground fog, grass tufts.
    private var drifters: [(node: SKSpriteNode, speed: CGFloat, span: CGFloat)] = []
    private var fgPines: [SKSpriteNode] = []

    private let starSpeed: CGFloat = 5
    private let ridgeSpeed: CGFloat = 14
    private let farSpeed: CGFloat = 26
    private let midSpeed: CGFloat = 45
    private let mistSpeed: CGFloat = 13
    private let nearSpeed: CGFloat = 72
    private let fgSpeed: CGFloat = 172
    static let groundSpeed: CGFloat = 150

    init(size: CGSize, stage: GameStage, lowGraphics: Bool = false) {
        self.sceneSize = size
        self.stage = stage
        self.lowGraphics = lowGraphics
        self.theme = StageTheme.theme(for: stage)
        super.init()
        buildSky()
        buildStars()
        buildMoon()
        buildWebs()
        buildRidgeLayer()
        buildSceneryLayer(far: true)
        buildHaze()
        buildMidLayer()
        buildMist()
        buildSceneryLayer(far: false)
        buildGround()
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

    private func buildMoon() {
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: theme.moonTint, key: "moon", size: 300))
        glow.size = CGSize(width: 390 * theme.moonScale, height: 390 * theme.moonScale)
        glow.position = CGPoint(x: 1130, y: 636)
        glow.blendMode = .add
        glow.alpha = 0.6
        glow.zPosition = -86
        addChild(glow)
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.05, duration: 3.2),
            SKAction.scale(to: 0.98, duration: 3.2)
        ])
        pulse.timingMode = .easeInEaseOut
        glow.run(SKAction.repeatForever(pulse))
        let moon = SKSpriteNode(texture: TextureFactory.moon())
        moon.size = CGSize(width: 104 * theme.moonScale, height: 104 * theme.moonScale)
        moon.position = glow.position
        moon.color = theme.moonTint
        moon.colorBlendFactor = 0.25
        moon.zPosition = -85
        addChild(moon)
    }

    /// Decorative webs in the top corners, each with a tiny ambient spider
    /// hanging on a thread and swaying gently. Pure decoration.
    private func buildWebs() {
        let webTex = TextureFactory.web()
        let left = SKSpriteNode(texture: webTex)
        left.size = CGSize(width: 190, height: 190)
        left.anchorPoint = CGPoint(x: 0, y: 1)
        left.position = CGPoint(x: 0, y: sceneSize.height)
        left.zPosition = -80
        addChild(left)
        let right = SKSpriteNode(texture: webTex)
        right.size = CGSize(width: 190, height: 190)
        right.anchorPoint = CGPoint(x: 1, y: 1)
        right.position = CGPoint(x: sceneSize.width, y: sceneSize.height)
        right.xScale = -1
        right.zPosition = -80
        addChild(right)
        addHangingSpider(at: CGPoint(x: 168, y: sceneSize.height), thread: 74, size: 30)
        addHangingSpider(at: CGPoint(x: sceneSize.width - 226, y: sceneSize.height), thread: 116, size: 24)
    }

    private func addHangingSpider(at top: CGPoint, thread: CGFloat, size: CGFloat) {
        let pivot = SKNode()
        pivot.position = top
        pivot.zPosition = -79
        let line = SKShapeNode()
        let path = CGMutablePath()
        path.move(to: CGPoint.zero)
        path.addLine(to: CGPoint(x: 0, y: -thread))
        line.path = path
        line.strokeColor = UIColor.white.withAlphaComponent(0.4)
        line.lineWidth = 1.2
        pivot.addChild(line)
        let spider = SKSpriteNode(texture: TextureFactory.spiderBody(for: .crawler))
        spider.size = CGSize(width: size * (110.0 / 86.0), height: size)
        spider.position = CGPoint(x: 0, y: -thread - size * 0.3)
        spider.zRotation = .pi   // hanging head-down from its thread
        pivot.addChild(spider)
        addChild(pivot)
        let sway = SKAction.sequence([
            SKAction.rotate(toAngle: 0.055, duration: 1.6),
            SKAction.rotate(toAngle: -0.055, duration: 1.6)
        ])
        sway.timingMode = .easeInEaseOut
        pivot.run(SKAction.repeatForever(sway))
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

    /// Width-to-height ratio of one scenery sprite for the active scenery kind.
    private var sceneryAspect: CGFloat {
        switch theme.scenery {
        case .pines, .deadTrees: return 120.0 / 220.0
        case .mountains:         return 220.0 / 200.0
        }
    }

    private func buildSceneryLayer(far: Bool) {
        let tex = sceneryTexture(far: far)
        let baseY = ParallaxBackground.groundHeight - (far ? 6 : 14)
        var x: CGFloat = -60
        while x < sceneSize.width + 160 {
            let sprite = SKSpriteNode(texture: tex)
            let h: CGFloat
            switch theme.scenery {
            case .mountains: h = far ? CGFloat.random(in: 150...210) : CGFloat.random(in: 200...280)
            default:         h = far ? CGFloat.random(in: 120...180) : CGFloat.random(in: 170...250)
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

    /// Generic scenery-layer builder used by the ridge and mid layers.
    private func makeScenery(kind: SceneryKind, color: UIColor, key: String,
                             heights: ClosedRange<CGFloat>, spacing: ClosedRange<CGFloat>,
                             baseY: CGFloat, z: CGFloat) -> [SKSpriteNode] {
        let tex: SKTexture
        switch kind {
        case .pines:     tex = TextureFactory.pine(color: color, key: key)
        case .mountains: tex = TextureFactory.mountain(color: color, key: key)
        case .deadTrees: tex = TextureFactory.deadTree(color: color, key: key)
        }
        let aspect: CGFloat = kind == .mountains ? 220.0 / 200.0 : 120.0 / 220.0
        var sprites: [SKSpriteNode] = []
        var x: CGFloat = -60
        while x < sceneSize.width + 200 {
            let sprite = SKSpriteNode(texture: tex)
            let h = CGFloat.random(in: heights)
            sprite.size = CGSize(width: h * aspect, height: h)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position = CGPoint(x: x, y: baseY)
            sprite.zPosition = z
            addChild(sprite)
            sprites.append(sprite)
            x += CGFloat.random(in: spacing)
        }
        return sprites
    }

    /// Distant mountain ridge behind everything (stages 1–2 only).
    private func buildRidgeLayer() {
        guard stage != .hauntedHollow else { return }
        ridgeLayer = makeScenery(kind: .mountains, color: theme.ridgeColor,
                                 key: "s\(stage.rawValue)-ridge",
                                 heights: 180...280, spacing: 150...280,
                                 baseY: ParallaxBackground.groundHeight - 2, z: -70)
    }

    /// Mid-depth scenery layer, between the far and near silhouettes.
    private func buildMidLayer() {
        let heights: ClosedRange<CGFloat> = theme.scenery == .mountains ? 165...235 : 140...205
        let spacing: ClosedRange<CGFloat> = theme.scenery == .mountains ? 120...210 : 75...140
        midLayer = makeScenery(kind: theme.scenery, color: theme.midColor,
                               key: "s\(stage.rawValue)-mid",
                               heights: heights, spacing: spacing,
                               baseY: ParallaxBackground.groundHeight - 10, z: -50)
    }

    /// Translucent haze bands floating between the scenery depths.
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
        switch theme.scenery {
        case .mountains: return far ? CGFloat.random(in: 90...180) : CGFloat.random(in: 140...240)
        default:         return far ? CGFloat.random(in: 55...120) : CGFloat.random(in: 90...170)
        }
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

    /// Soft white-blue fog banks hugging the track, drifting with the world.
    private func buildGroundFog() {
        let count = lowGraphics ? 2 : 4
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

    /// Fastest layer: oversized near-black pines towering past the frame and
    /// grass tufts along the bottom edge. (Inside the background node, so the
    /// silhouettes frame the scene from behind the train.)
    private func buildForeground() {
        let fgColor = UIColor(hex: 0x050D14)
        for i in 0..<3 {
            let pine = SKSpriteNode(texture: TextureFactory.pine(color: fgColor, key: "fg"))
            let h = CGFloat.random(in: 400...480)
            pine.size = CGSize(width: h * (120.0 / 220.0), height: h)
            pine.anchorPoint = CGPoint(x: 0.5, y: 0)
            pine.position = CGPoint(x: 200 + CGFloat(i) * 1250, y: -46)
            pine.zPosition = -5
            addChild(pine)
            fgPines.append(pine)
        }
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

    // MARK: - Per-frame

    func update(dt: CGFloat) {
        scrollTiles(starTiles, speed: starSpeed, dt: dt, tileWidth: sceneSize.width)
        scrollTiles(groundTiles, speed: ParallaxBackground.groundSpeed, dt: dt, tileWidth: 256)
        scrollScenery(ridgeLayer, speed: ridgeSpeed, dt: dt) { CGFloat.random(in: 150...280) }
        scrollScenery(farLayer, speed: farSpeed, dt: dt) { self.scenerySpacing(far: true) }
        scrollScenery(midLayer, speed: midSpeed, dt: dt) { self.scenerySpacing(far: false) }
        scrollScenery(nearLayer, speed: nearSpeed, dt: dt) { self.scenerySpacing(far: false) }
        scrollScenery(fgPines, speed: fgSpeed, dt: dt) { 1250 }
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
