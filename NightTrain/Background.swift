import SpriteKit

/// Layered night background: gradient sky, twinkling stars, a glowing moon,
/// two depths of pine silhouettes, drifting mist, and the scrolling rail bed.
/// Each layer moves at its own speed to sell the train's motion.
final class ParallaxBackground: SKNode {

    static let groundHeight: CGFloat = 176

    private let sceneSize: CGSize
    private var starTiles: [SKSpriteNode] = []
    private var groundTiles: [SKSpriteNode] = []
    private var farPines: [SKSpriteNode] = []
    private var nearPines: [SKSpriteNode] = []
    private var mists: [SKSpriteNode] = []

    private let starSpeed: CGFloat = 5
    private let farSpeed: CGFloat = 26
    private let mistSpeed: CGFloat = 13
    private let nearSpeed: CGFloat = 72
    static let groundSpeed: CGFloat = 150

    init(size: CGSize) {
        self.sceneSize = size
        super.init()
        buildSky()
        buildStars()
        buildMoon()
        buildPineLayer(far: true)
        buildMist()
        buildPineLayer(far: false)
        buildGround()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not used") }

    private func buildSky() {
        let sky = SKSpriteNode(texture: TextureFactory.sky(size: sceneSize))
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
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xE8E4C8), key: "moon", size: 300))
        glow.size = CGSize(width: 300, height: 300)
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
        moon.size = CGSize(width: 104, height: 104)
        moon.position = glow.position
        moon.zPosition = -85
        addChild(moon)
    }

    private func buildPineLayer(far: Bool) {
        let color = far ? UIColor(hex: 0x1C2B45) : UIColor(hex: 0x101A2C)
        let tex = TextureFactory.pine(color: color, key: far ? "far" : "near")
        let baseY = ParallaxBackground.groundHeight - (far ? 6 : 14)
        var x: CGFloat = -60
        while x < sceneSize.width + 160 {
            let pine = SKSpriteNode(texture: tex)
            let h = far ? CGFloat.random(in: 120...180) : CGFloat.random(in: 170...250)
            pine.size = CGSize(width: h * (120.0 / 220.0), height: h)
            pine.anchorPoint = CGPoint(x: 0.5, y: 0)
            pine.position = CGPoint(x: x, y: baseY)
            pine.zPosition = far ? -60 : -40
            addChild(pine)
            if far { farPines.append(pine) } else { nearPines.append(pine) }
            x += far ? CGFloat.random(in: 55...120) : CGFloat.random(in: 90...170)
        }
    }

    private func buildMist() {
        for i in 0..<4 {
            let mist = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xBFD0E8), key: "mist", size: 300))
            mist.size = CGSize(width: CGFloat.random(in: 420...640), height: CGFloat.random(in: 60...100))
            mist.position = CGPoint(x: CGFloat(i) * 380 + CGFloat.random(in: 0...120),
                                    y: ParallaxBackground.groundHeight + CGFloat.random(in: 6...54))
            mist.alpha = CGFloat.random(in: 0.05...0.11)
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
            let tile = SKSpriteNode(texture: TextureFactory.groundStrip())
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
        scrollPines(farPines, speed: farSpeed, dt: dt)
        scrollPines(nearPines, speed: nearSpeed, dt: dt)
        for (i, mist) in mists.enumerated() {
            mist.position.x -= (mistSpeed + CGFloat(i) * 3) * dt
            if mist.position.x + mist.size.width / 2 < -80 {
                mist.position.x = sceneSize.width + mist.size.width / 2 + 60
                mist.position.y = ParallaxBackground.groundHeight + CGFloat.random(in: 6...54)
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

    private func scrollPines(_ pines: [SKSpriteNode], speed: CGFloat, dt: CGFloat) {
        var maxX: CGFloat = 0
        for pine in pines { maxX = max(maxX, pine.position.x) }
        for pine in pines {
            pine.position.x -= speed * dt
            if pine.position.x < -110 {
                maxX += CGFloat.random(in: 55...150)
                pine.position.x = maxX
            }
        }
    }
}
