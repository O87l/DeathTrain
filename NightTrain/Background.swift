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

    static func theme(for stage: GameStage) -> StageTheme {
        switch stage {
        case .pineForest:
            return StageTheme(
                skyTop: Palette.nightTop, skyMid: Palette.nightMid,
                skyBand: UIColor(hex: 0x3A3560), skyHorizon: Palette.nightHorizon,
                farColor: UIColor(hex: 0x1C2B45), nearColor: UIColor(hex: 0x101A2C),
                scenery: .pines, moonScale: 1.0, moonTint: UIColor(hex: 0xF5EFD8),
                mistColor: UIColor(hex: 0xBFD0E8), mistAlpha: 0.05...0.11, mistCount: 4, mistSpread: 54,
                groundTop: UIColor(hex: 0x27333F), groundMid: UIColor(hex: 0x131A22),
                groundBottom: UIColor(hex: 0x0A0F14))
        case .mistyMountains:
            return StageTheme(
                skyTop: UIColor(hex: 0x171233), skyMid: UIColor(hex: 0x2E2450),
                skyBand: UIColor(hex: 0x54456E), skyHorizon: UIColor(hex: 0x6B5878),
                farColor: UIColor(hex: 0x2A2140), nearColor: UIColor(hex: 0x1A1428),
                scenery: .mountains, moonScale: 1.1, moonTint: UIColor(hex: 0xEDE6F5),
                mistColor: UIColor(hex: 0xCFC4E4), mistAlpha: 0.10...0.20, mistCount: 6, mistSpread: 64,
                groundTop: UIColor(hex: 0x2E2A3A), groundMid: UIColor(hex: 0x1B1826),
                groundBottom: UIColor(hex: 0x0D0B14))
        case .hauntedHollow:
            return StageTheme(
                skyTop: UIColor(hex: 0x041A18), skyMid: UIColor(hex: 0x0C2E28),
                skyBand: UIColor(hex: 0x14453A), skyHorizon: UIColor(hex: 0x1E5B47),
                farColor: UIColor(hex: 0x0E2A22), nearColor: UIColor(hex: 0x071A14),
                scenery: .deadTrees, moonScale: 1.5, moonTint: UIColor(hex: 0xDFF5D8),
                mistColor: UIColor(hex: 0xBFE8D8), mistAlpha: 0.10...0.22, mistCount: 7, mistSpread: 84,
                groundTop: UIColor(hex: 0x22332C), groundMid: UIColor(hex: 0x121E18),
                groundBottom: UIColor(hex: 0x070D0A))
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
    private var farLayer: [SKSpriteNode] = []
    private var nearLayer: [SKSpriteNode] = []
    private var mists: [SKSpriteNode] = []

    private let starSpeed: CGFloat = 5
    private let farSpeed: CGFloat = 26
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
        buildMoon()
        buildSceneryLayer(far: true)
        buildMist()
        buildSceneryLayer(far: false)
        buildGround()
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
        glow.size = CGSize(width: 300 * theme.moonScale, height: 300 * theme.moonScale)
        glow.position = CGPoint(x: 1130, y: 636)
        glow.blendMode = .add
        glow.alpha = 0.55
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

    // MARK: - Per-frame

    func update(dt: CGFloat) {
        scrollTiles(starTiles, speed: starSpeed, dt: dt, tileWidth: sceneSize.width)
        scrollTiles(groundTiles, speed: ParallaxBackground.groundSpeed, dt: dt, tileWidth: 256)
        scrollScenery(farLayer, speed: farSpeed, dt: dt)
        scrollScenery(nearLayer, speed: nearSpeed, dt: dt)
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

    private func scrollScenery(_ sprites: [SKSpriteNode], speed: CGFloat, dt: CGFloat) {
        var maxX: CGFloat = 0
        for sprite in sprites { maxX = max(maxX, sprite.position.x) }
        for sprite in sprites {
            sprite.position.x -= speed * dt
            if sprite.position.x < -160 {
                maxX += scenerySpacing(far: false)
                sprite.position.x = maxX
            }
        }
    }
}
