import SpriteKit
import UIKit

/// Death Train — main game scene.
/// Side-view train defense: 1–4 fuzzy heroes ride the wagon and shoot spiders
/// (five types: crawlers, speeders, webbers, tanks, spitters) before they bite
/// or spit the train apart. Three stages of five waves each; the Death Spider
/// boss closes every stage. Collisions are manual distance checks (no physics
/// engine) to keep behavior predictable.
final class GameScene: SKScene {

    // Set by ContentView before presentation
    /// Fur color per hero slot; slot 0 is the player. Count = team size (1–4).
    var teamColors: [HeroColor] = [.dustyBlue]
    /// The player's display name ("" → the hero is tagged "YOU").
    var playerName: String = ""
    /// The stage this run starts on.
    var stage: GameStage = .pineForest
    /// Called once when a stage's boss falls (ContentView persists the unlock).
    var onStageCleared: ((GameStage) -> Void)?
    /// Called at every wave start with the continuous difficulty wave
    /// (ContentView persists the best wave reached).
    var onWaveReached: ((Int) -> Void)?
    var onExitToMenu: (() -> Void)?
    var demoMode = false
    private var demoPanelTimer: Double = 0

    // Options (set by ContentView from the persisted settings)
    /// Graphics = Low: fewer particles and mist layers.
    var lowGraphics = false
    /// Screen Shake toggle from Options.
    var screenShakeEnabled = true

    private enum Phase { case fighting, intermission, stageClear, victory, gameOver }
    private var phase: Phase = .fighting
    private var isGamePaused = false
    private var didSetup = false

    // Layers
    private let worldNode = SKNode()
    private var background: ParallaxBackground!
    private var train: TrainNode!
    private var heroes: [HeroNode] = []          // heroes[0] is the player
    private var hud: HUDNode!
    private var upgradePanel: UpgradePanel!
    private var overlayNode: SKNode?             // pause / game-over modal

    // Run state
    private var stats = PlayerStats()
    private var gems = 0
    private var wave = 0
    private var trainHP: Double = 100

    // Combat state
    private struct Bullet {
        var node: SKSpriteNode
        var velocity: CGVector
        var damage: Double
        var traveled: CGFloat
    }
    private var bullets: [Bullet] = []
    private var spiders: [SpiderNode] = []
    private var boss: BossNode?
    private var webLines: [(spider: SpiderNode, line: SKShapeNode)] = []

    /// A venom blob in flight, lobbed by a spitter toward a point on the train.
    private struct VenomBlob {
        var node: SKSpriteNode
        var velocity: CGVector
        var targetX: CGFloat
    }
    private var venomBlobs: [VenomBlob] = []

    private var spidersToSpawn = 0
    private var spawnTimer: Double = 0
    private var spawnInterval: Double = 1.2
    private var waveSpiderHP: Double = 20
    private var waveSpiderSpeed: CGFloat = 36
    /// True after Stage 3 is cleared and the player chose to keep riding.
    private var endlessMode = false

    /// Continuous difficulty index across stages: stage 1 waves are 1–5,
    /// stage 2 waves 6–10, stage 3 waves 11–15, endless keeps counting up.
    private var difficultyWave: Int { stage.rawValue * 5 + wave }
    /// Mild team-size balancing so Solo stays fair (fewer heroes = softer spiders).
    private var teamHPFactor: Double { [0.80, 0.92, 1.0, 1.06][min(3, max(0, heroes.count - 1))] }
    private var teamSpeedFactor: CGFloat { [0.90, 0.95, 1.0, 1.0][min(3, max(0, heroes.count - 1))] }
    private var teamCountFactor: Double { [0.85, 0.93, 1.0, 1.05][min(3, max(0, heroes.count - 1))] }

    private var isTouching = false
    private var touchPoint = CGPoint.zero
    private var playerCooldown: Double = 0
    private var helperCooldowns: [Double] = [0, 0, 0, 0]
    private var turretCooldown: Double = 0

    // Screen shake
    private var shakeTime: Double = 0
    private var shakeDuration: Double = 0.3
    private var shakeMagnitude: CGFloat = 0

    private var lastTime: TimeInterval = 0

    static let spiderGroundY: CGFloat = 206

    // MARK: - Setup

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        guard !didSetup else { return }
        didSetup = true

        Effects.lowPower = lowGraphics
        backgroundColor = StageTheme.theme(for: stage).skyTop
        background = ParallaxBackground(size: size, stage: stage, lowGraphics: lowGraphics)
        background.zPosition = -10
        addChild(background)
        addChild(worldNode)

        train = TrainNode()
        worldNode.addChild(train)
        buildHeroes()

        hud = HUDNode(size: size)
        addChild(hud)
        hud.setGems(0)
        hud.setTrainHP(current: trainHP, max: stats.maxTrainHP)

        upgradePanel = UpgradePanel(size: size)
        addChild(upgradePanel)

        // Atmosphere overlays: a moonlight wash from the top and a vignette,
        // above the world but below the HUD and panels
        let topLight = SKSpriteNode(texture: TextureFactory.topLight(size: size))
        topLight.size = size
        topLight.position = CGPoint(x: size.width / 2, y: size.height / 2)
        topLight.blendMode = .add
        topLight.zPosition = 88
        addChild(topLight)
        let vignette = SKSpriteNode(texture: TextureFactory.vignette(size: size))
        vignette.size = size
        vignette.position = CGPoint(x: size.width / 2, y: size.height / 2)
        vignette.zPosition = 90
        addChild(vignette)

        registerAppStateObservers()
        startWave(demoMode ? 4 : 1)
    }

    private func buildHeroes() {
        // Team of 1–4: heroes stand evenly spaced across the wagon deck.
        // The player always takes the front slot (right, nearest the engine);
        // AI helpers fill the remaining slots leftward, in slot order.
        let colors = teamColors.isEmpty ? [HeroColor.dustyBlue] : Array(teamColors.prefix(4))
        let count = colors.count
        let left: CGFloat = 168, right: CGFloat = 456
        let slotX: [CGFloat] = (0..<count).map { i in
            count == 1 ? 312 : left + (right - left) * CGFloat(i) / CGFloat(count - 1)
        }
        for i in 0..<count {
            let isPlayer = i == 0
            let x = isPlayer ? slotX[count - 1] : slotX[count - 2 - (i - 1)]
            let hero = HeroNode(fur: colors[i], isPlayer: isPlayer)
            hero.position = CGPoint(x: x, y: TrainNode.deckY + 55)
            hero.zPosition = 4
            if isPlayer {
                hero.showName(playerName.isEmpty ? "YOU" : playerName)
            }
            worldNode.addChild(hero)
            heroes.append(hero)
        }
    }

    // MARK: - App lifecycle (pause when backgrounded)

    private func registerAppStateObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground),
                                               name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appWillEnterForeground),
                                               name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    @objc private func appDidEnterBackground() { isPaused = true }

    @objc private func appWillEnterForeground() {
        lastTime = 0
        if !isGamePaused { isPaused = false }
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: - Waves & spawning

    private func startWave(_ n: Int) {
        wave = n
        onWaveReached?(difficultyWave)
        hud.setStageWave(stage: stage.rawValue + 1, wave: n)
        phase = .fighting
        let diff = difficultyWave
        let isBossWave = n % 5 == 0
        if isBossWave {
            spawnBoss()
            spidersToSpawn = 3 + diff / 2
        } else {
            spidersToSpawn = Int((Double(6 + 2 * diff) * teamCountFactor).rounded())
        }
        waveSpiderHP = (20 * (1 + 0.22 * Double(diff - 1)) + Double(diff) * 2) * teamHPFactor
        waveSpiderSpeed = min(72, 34 + CGFloat(diff) * 1.6) * teamSpeedFactor
        spawnInterval = max(0.5, 1.35 - Double(diff) * 0.05)
        spawnTimer = 0.6
        showWaveBanner(boss: isBossWave)
    }

    private func spawnBoss() {
        let b = BossNode(hp: 850 + Double(difficultyWave) * 130)
        b.position = CGPoint(x: 1580, y: 336)
        b.zPosition = 5
        worldNode.addChild(b)
        boss = b
        AudioEngine.shared.roar()
        hud.showBossBar(true)
        hud.setBossHP(fraction: 1)
    }

    /// Weighted type pick; stronger types unlock as the run progresses.
    private func pickSpiderKind() -> SpiderNode.Kind {
        let diff = difficultyWave
        var weights: [(SpiderNode.Kind, Double)] = [(.crawler, 5.0), (.webber, 1.6)]
        if diff >= 2 { weights.append((.speeder, 2.2)) }
        if diff >= 3 { weights.append((.spitter, 1.5)) }
        if diff >= 4 { weights.append((.tank, 1.1)) }
        let total = weights.reduce(0) { $0 + $1.1 }
        var roll = Double.random(in: 0..<total)
        for (kind, weight) in weights {
            roll -= weight
            if roll <= 0 { return kind }
        }
        return .crawler
    }

    private func spawnSpider() {
        let kind = pickSpiderKind()
        let hpScale: Double
        let speedScale: CGFloat
        switch kind {
        case .tank:    hpScale = 6.0; speedScale = 0.45
        case .speeder: hpScale = 0.45; speedScale = 1.9
        case .spitter: hpScale = 1.3; speedScale = 0.8
        case .crawler, .webber: hpScale = 1.0; speedScale = 1.0
        }
        let hp = waveSpiderHP * hpScale * Double.random(in: 0.9...1.15)
        let spider = SpiderNode(kind: kind, hp: hp,
                                speed: waveSpiderSpeed * speedScale * CGFloat.random(in: 0.92...1.08))
        spider.zPosition = 5
        switch kind {
        case .webber:
            spider.position = CGPoint(x: CGFloat.random(in: 860...1260), y: 800)
            worldNode.addChild(spider)
            spiders.append(spider)
            let line = SKShapeNode()
            line.strokeColor = UIColor.white.withAlphaComponent(0.45)
            line.lineWidth = 1.5
            line.zPosition = 3
            worldNode.addChild(line)
            webLines.append((spider, line))
            updateWebLine(for: spider)
        case .spitter:
            spider.position = CGPoint(x: 1420 + CGFloat.random(in: 0...120), y: GameScene.spiderGroundY)
            spider.stopX = CGFloat.random(in: 985...1090)
            worldNode.addChild(spider)
            spiders.append(spider)
        case .crawler, .speeder, .tank:
            spider.position = CGPoint(x: 1420 + CGFloat.random(in: 0...120), y: GameScene.spiderGroundY)
            if kind == .crawler {
                spider.gemValue = Int.random(in: 0...10) < 6 ? 1 : 2
            }
            worldNode.addChild(spider)
            spiders.append(spider)
        }
    }

    private func spawnMinion(from boss: BossNode) {
        let spider = SpiderNode(kind: .crawler, hp: waveSpiderHP * 0.8, speed: waveSpiderSpeed + 6)
        spider.position = CGPoint(x: boss.position.x - 130, y: GameScene.spiderGroundY)
        spider.gemValue = 1
        spider.zPosition = 5
        worldNode.addChild(spider)
        spiders.append(spider)
    }

    private func updateWebLine(for spider: SpiderNode) {
        guard let entry = webLines.first(where: { $0.spider === spider }) else { return }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: spider.position.x, y: size.height + 12))
        path.addLine(to: CGPoint(x: spider.position.x, y: spider.position.y + 30))
        entry.line.path = path
    }

    private func removeWebLine(for spider: SpiderNode) {
        if let idx = webLines.firstIndex(where: { $0.spider === spider }) {
            webLines[idx].line.removeFromParent()
            webLines.remove(at: idx)
        }
    }

    private func showWaveBanner(boss isBoss: Bool) {
        let banner = SKNode()
        banner.zPosition = 150
        banner.position = CGPoint(x: size.width / 2, y: size.height / 2 + 96)
        let title = UIBuilder.label(isBoss ? "☠ WAVE \(wave) ☠" : "WAVE \(wave)", size: 54,
                                    color: isBoss ? UIColor(hex: 0xFF9A8A) : UIColor(hex: 0xEAF1FF))
        banner.addChild(title)
        let sub = UIBuilder.label(isBoss ? "The Death Spider approaches…" : "\(stage.displayName) — defend the train!",
                                  size: 22, color: UIColor(hex: 0x9FB4D8), bold: false)
        sub.position = CGPoint(x: 0, y: -46)
        banner.addChild(sub)
        banner.alpha = 0
        banner.setScale(0.85)
        addChild(banner)
        banner.run(SKAction.sequence([
            SKAction.group([SKAction.fadeIn(withDuration: 0.3), SKAction.scale(to: 1.0, duration: 0.3)]),
            SKAction.wait(forDuration: 1.1),
            SKAction.fadeOut(withDuration: 0.4),
            SKAction.removeFromParent()
        ]))
    }

    // MARK: - Touch

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let point = touch.location(in: self)

        if isGamePaused || phase == .gameOver || phase == .stageClear || phase == .victory {
            if let name = findButtonName(at: point, names: ["btn_resume", "btn_restart", "btn_menu",
                                                            "btn_next_stage", "btn_endless"]) {
                switch name {
                case "btn_resume": resumeGame()
                case "btn_restart": restartGame()
                case "btn_menu": onExitToMenu?()
                case "btn_next_stage": nextStage()
                case "btn_endless": startEndless()
                default: break
                }
            }
            return
        }
        if phase == .intermission {
            var names: Set<String> = ["next_wave"]
            for kind in UpgradeKind.allCases { names.insert(kind.buttonName) }
            if let name = findButtonName(at: point, names: names) {
                if name == "next_wave" {
                    upgradePanel.hide()
                    startWave(wave + 1)
                } else if let kind = UpgradeKind.allCases.first(where: { $0.buttonName == name }) {
                    buyUpgrade(kind)
                }
            }
            return
        }
        if findButtonName(at: point, names: ["btn_pause"]) != nil {
            pauseGame()
            return
        }
        isTouching = true
        touchPoint = point
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isTouching, let touch = touches.first else { return }
        touchPoint = touch.location(in: self)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        isTouching = false
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        isTouching = false
    }

    /// Finds a named button container at a point, walking up from the deepest node.
    private func findButtonName(at point: CGPoint, names: Set<String>) -> String? {
        for node in nodes(at: point) {
            var current: SKNode? = node
            while let n = current {
                if let name = n.name, names.contains(name) { return name }
                current = n.parent
            }
        }
        return nil
    }

    override func update(_ currentTime: TimeInterval) {
        runGameLoop(currentTime)
    }
}

// MARK: - Game loop & combat (same-file extension so it can use private state)

extension GameScene {

    /// Called from `update(_:)` in the main class (overrides can't live in extensions).
    func runGameLoop(_ currentTime: TimeInterval) {
        var dt = lastTime == 0 ? 0 : currentTime - lastTime
        lastTime = currentTime
        dt = min(dt, 0.05)
        if isGamePaused || isPaused { return }
        let fdt = CGFloat(dt)

        // The world always scrolls — even between waves the train rolls on.
        background.update(dt: fdt)
        train.update(dt: fdt, worldSpeed: ParallaxBackground.groundSpeed)
        updateShake(dt: dt)

        if demoMode {
            if phase == .fighting, let hero = heroes.first {
                isTouching = true
                if let target = nearestEnemyPosition(to: hero.position, maxRange: 1400) { touchPoint = target }
                demoPanelTimer = 0
            } else if phase == .intermission {
                demoPanelTimer += dt
                if demoPanelTimer > 2.5 { upgradePanel.hide(); startWave(wave + 1) }
            } else if phase == .stageClear {
                demoPanelTimer += dt
                if demoPanelTimer > 2.5 { nextStage() }
            }
        }
        guard phase == .fighting else { return }

        updateSpawning(dt: dt)
        updateSpiders(dt: dt, fdt: fdt)
        updateBoss(dt: dt)
        updateVenom(dt: dt, fdt: fdt)
        updateFiring(dt: dt)
        updateBullets(dt: dt, fdt: fdt)

        if spidersToSpawn == 0 && spiders.isEmpty && boss == nil {
            waveCleared()
        }
    }

    // MARK: Spawning

    private func updateSpawning(dt: Double) {
        guard spidersToSpawn > 0 else { return }
        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawnTimer = spawnInterval * Double.random(in: 0.75...1.25)
            spidersToSpawn -= 1
            spawnSpider()
        }
    }

    // MARK: Enemies

    private func updateSpiders(dt: Double, fdt: CGFloat) {
        for spider in spiders {
            switch spider.state {
            case .descending:
                spider.position.y -= 95 * fdt
                updateWebLine(for: spider)
                if spider.position.y <= 336 {
                    removeWebLine(for: spider)
                    spider.state = .falling
                }
            case .falling:
                spider.position.y -= 640 * fdt
                if spider.position.y <= GameScene.spiderGroundY {
                    spider.position.y = GameScene.spiderGroundY
                    spider.biteX = min(786, max(170, spider.position.x))
                    spider.state = .crawling
                    spider.setShadowVisible(true)
                }
            case .crawling:
                if spider.kind == .spitter && spider.position.x <= spider.stopX {
                    spider.state = .ranged
                } else if spider.position.x > spider.biteX + 1 {
                    spider.position.x -= spider.moveSpeed * fdt
                    if spider.kind == .speeder {
                        // Weave up and down while charging in
                        spider.zigzagPhase += dt * 9
                        spider.position.y = GameScene.spiderGroundY + CGFloat(sin(spider.zigzagPhase)) * 9
                    }
                    if spider.position.x <= spider.biteX {
                        spider.position.x = spider.biteX
                        spider.position.y = GameScene.spiderGroundY
                        spider.state = .biting
                    }
                } else {
                    spider.state = .biting
                }
            case .ranged:
                // Spitter holds its ground and lobs venom at the train.
                spider.spitTimer += dt
                if spider.spitTimer >= 2.3 {
                    spider.spitTimer = 0
                    lobVenom(from: spider)
                }
            case .biting:
                spider.biteTimer += dt
                if spider.biteTimer >= 0.6 {
                    spider.biteTimer = 0
                    damageTrain(spider.biteDamage)
                }
            }
        }
    }

    private func updateBoss(dt: Double) {
        guard let boss = boss else { return }
        if boss.position.x > boss.stopX {
            boss.position.x -= boss.moveSpeed * CGFloat(dt)
        } else {
            boss.minionTimer += dt
            if boss.minionTimer >= 4.5 && spiders.count < 7 {
                boss.minionTimer = 0
                spawnMinion(from: boss)
            }
        }
        hud.setBossHP(fraction: boss.hpFraction)
    }

    // MARK: Venom (spitter projectiles)

    /// Lobs a venom blob from the spitter toward a point on the train.
    /// Flight time is fixed; the arc is solved so the blob lands on target —
    /// unless a bullet shoots it down first.
    private func lobVenom(from spider: SpiderNode) {
        let node = SKSpriteNode(texture: TextureFactory.venom())
        node.size = CGSize(width: 26, height: 26)
        node.position = CGPoint(x: spider.position.x - 34, y: spider.position.y + 28)
        node.zPosition = 18
        worldNode.addChild(node)
        let targetX = CGFloat.random(in: 240...740)
        let flightTime: CGFloat = 0.95
        let gravity: CGFloat = 620
        let vx = (targetX - node.position.x) / flightTime
        let vy = (315 - node.position.y) / flightTime + 0.5 * gravity * flightTime
        venomBlobs.append(VenomBlob(node: node, velocity: CGVector(dx: vx, dy: vy), targetX: targetX))
    }

    private func updateVenom(dt: Double, fdt: CGFloat) {
        guard !venomBlobs.isEmpty else { return }
        var kept: [VenomBlob] = []
        for var blob in venomBlobs {
            blob.velocity.dy -= 620 * fdt
            blob.node.position.x += blob.velocity.dx * fdt
            blob.node.position.y += blob.velocity.dy * fdt
            if blob.node.position.x <= blob.targetX || blob.node.position.y <= 200 {
                Effects.venomSplash(at: blob.node.position, in: worldNode)
                damageTrain(6)
                blob.node.removeFromParent()
            } else {
                kept.append(blob)
            }
        }
        venomBlobs = kept
    }

    // MARK: Firing

    private func updateFiring(dt: Double) {
        // Player hero: fires toward the current touch point while touching.
        playerCooldown -= dt
        if isTouching, let hero = heroes.first {
            let angle = atan2(touchPoint.y - hero.position.y, touchPoint.x - hero.position.x)
            hero.aim(angle: angle)
            if playerCooldown <= 0 {
                playerCooldown = 1.0 / stats.fireRate
                let muzzle = hero.muzzlePosition(in: worldNode)
                fireBullet(from: muzzle, angle: angle, damage: stats.rifleDamage)
                AudioEngine.shared.shot()
                hero.playRecoil()
                Effects.muzzleFlash(at: muzzle, angle: angle, in: worldNode)
            }
        }
        // Helper heroes: auto-fire at the nearest enemy, slower rate.
        for i in 1..<heroes.count {
            helperCooldowns[i] -= dt
            guard helperCooldowns[i] <= 0 else { continue }
            let hero = heroes[i]
            guard let target = nearestEnemyPosition(to: hero.position, maxRange: 980) else { continue }
            helperCooldowns[i] = (1.0 / stats.helperFireRate) * Double.random(in: 0.9...1.15)
            let angle = atan2(target.y - hero.position.y, target.x - hero.position.x)
            hero.aim(angle: angle)
            let muzzle = hero.muzzlePosition(in: worldNode)
            fireBullet(from: muzzle, angle: angle + CGFloat.random(in: -0.03...0.03),
                       damage: stats.helperDamage)
            AudioEngine.shared.shot()
            hero.playRecoil()
            Effects.muzzleFlash(at: muzzle, angle: angle, in: worldNode)
        }
        // Wagon turret (upgrade): auto-fires from the cab roof.
        if stats.turretLevel > 0 {
            turretCooldown -= dt
            if let target = nearestEnemyPosition(to: TrainNode.turretBasePos, maxRange: 1050) {
                let base = TrainNode.turretBasePos
                let angle = atan2(target.y - base.y, target.x - base.x)
                train.aimTurret(angle: angle)
                if turretCooldown <= 0 {
                    turretCooldown = 1.0 / stats.turretFireRate
                    let muzzle = train.turretMuzzlePosition(in: worldNode)
                    fireBullet(from: muzzle, angle: angle, damage: stats.turretDamage)
                    AudioEngine.shared.shot()
                    Effects.muzzleFlash(at: muzzle, angle: angle, in: worldNode)
                }
            }
        }
    }

    private func nearestEnemyPosition(to point: CGPoint, maxRange: CGFloat) -> CGPoint? {
        var best: CGPoint?
        var bestDist = maxRange
        for spider in spiders {
            let d = spider.position.distance(to: point)
            if d < bestDist { bestDist = d; best = spider.position }
        }
        if let boss = boss {
            let d = boss.position.distance(to: point)
            if d < bestDist { best = boss.position }
        }
        return best
    }

    private func fireBullet(from start: CGPoint, angle: CGFloat, damage: Double) {
        let node = SKSpriteNode(texture: TextureFactory.tracer())
        node.size = CGSize(width: 34, height: 8)
        node.position = start
        node.zRotation = angle
        node.zPosition = 20
        node.blendMode = .add
        // Additive glow halo around the tracer
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        glow.size = CGSize(width: 30, height: 30)
        glow.blendMode = .add
        glow.alpha = 0.65
        glow.zPosition = -1
        node.addChild(glow)
        worldNode.addChild(node)
        let speed: CGFloat = 950
        bullets.append(Bullet(node: node,
                              velocity: CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed),
                              damage: damage, traveled: 0))
    }

    private func updateBullets(dt: Double, fdt: CGFloat) {
        var kept: [Bullet] = []
        var deadSpiders: [SpiderNode] = []
        var bossDied = false
        for var bullet in bullets {
            let dx = bullet.velocity.dx * fdt
            let dy = bullet.velocity.dy * fdt
            bullet.node.position.x += dx
            bullet.node.position.y += dy
            bullet.traveled += hypot(dx, dy)
            let pos = bullet.node.position
            var consumed = bullet.traveled > 1100 || pos.x > 1440 || pos.y < 140 || pos.y > 790
            if !consumed, let boss = boss, pos.distance(to: boss.position) < boss.radius {
                consumed = true
                Effects.hitSparks(at: pos, in: worldNode)
                AudioEngine.shared.hit()
                if boss.takeDamage(bullet.damage) { bossDied = true }
            }
            if !consumed {
                // Venom blobs can be shot down mid-flight.
                for (index, blob) in venomBlobs.enumerated() {
                    if pos.distance(to: blob.node.position) < 20 {
                        consumed = true
                        Effects.venomSplash(at: blob.node.position, in: worldNode)
                        blob.node.removeFromParent()
                        venomBlobs.remove(at: index)
                        break
                    }
                }
            }
            if !consumed {
                for spider in spiders {
                    if pos.distance(to: spider.position) < spider.radius {
                        consumed = true
                        Effects.hitSparks(at: pos, in: worldNode)
                        AudioEngine.shared.hit()
                        if spider.takeDamage(bullet.damage) { deadSpiders.append(spider) }
                        break
                    }
                }
            }
            if consumed {
                bullet.node.removeFromParent()
            } else {
                kept.append(bullet)
            }
        }
        bullets = kept
        // Removals happen after iteration to avoid mutating collections mid-loop.
        for spider in deadSpiders { killSpider(spider) }
        if bossDied { killBoss() }
    }

    // MARK: Kills, gems, damage

    private func killSpider(_ spider: SpiderNode) {
        spiders.removeAll { $0 === spider }
        removeWebLine(for: spider)
        Effects.deathPuff(at: spider.position, in: worldNode)
        Effects.soulWisps(at: spider.position, in: worldNode)
        AudioEngine.shared.death()
        dropGem(at: spider.position, value: spider.gemValue)
        spider.removeFromParent()
    }

    private func killBoss() {
        guard let boss = boss else { return }
        Effects.explosion(at: boss.position, in: worldNode)
        Effects.soulWisps(at: boss.position, in: worldNode)
        AudioEngine.shared.death()
        shake(magnitude: 9, duration: 0.5)
        dropGem(at: boss.position, value: 60)
        boss.removeFromParent()
        self.boss = nil
        hud.showBossBar(false)
    }

    private func dropGem(at position: CGPoint, value: Int) {
        gems += value
        hud.setGems(gems)
        let gem = SKSpriteNode(texture: TextureFactory.gem())
        gem.size = CGSize(width: 26, height: 26)
        gem.position = position
        gem.zPosition = 300
        addChild(gem)
        Effects.attachSparkleTrail(to: gem)
        let target = hud.gemTargetPoint
        let pop = SKAction.moveBy(x: 0, y: 26, duration: 0.16)
        pop.timingMode = .easeOut
        let fly = SKAction.move(to: target, duration: 0.5)
        fly.timingMode = .easeIn
        let shrink = SKAction.scale(to: 0.4, duration: 0.5)
        gem.run(SKAction.sequence([pop, SKAction.group([fly, shrink]), SKAction.removeFromParent()]))
        run(SKAction.sequence([
            SKAction.wait(forDuration: 0.62),
            SKAction.run { [weak self] in
                guard let self = self else { return }
                Effects.gemSparkle(at: target, in: self)
                AudioEngine.shared.gem()
            }
        ]))
    }

    private func damageTrain(_ amount: Double) {
        if demoMode { return }
        guard phase == .fighting else { return }
        trainHP -= amount
        Haptics.impact()
        hud.setTrainHP(current: trainHP, max: stats.maxTrainHP)
        train.playHitFeedback()
        shake(magnitude: 2.5, duration: 0.18)
        if trainHP <= 0 { gameOver() }
    }

    // MARK: Wave flow

    private func waveCleared() {
        let clearedBossWave = wave % 5 == 0
        if clearedBossWave && !endlessMode {
            // Stage boss down: bonus gems, unlock the next stage, show the
            // stage-clear (or victory) panel instead of the upgrade panel.
            gems += 25
            hud.setGems(gems)
            onStageCleared?(stage)
            if stage == .hauntedHollow {
                phase = .victory
                showOverlay(title: "🏆 VICTORY!",
                            titleColor: UIColor(hex: 0xFFE9A8),
                            info: "All 3 stages cleared — the night is yours!",
                            buttons: [("▶  ENDLESS MODE", "btn_endless", UIColor(hex: 0x2E7D5B)),
                                      ("MENU", "btn_menu", UIColor(hex: 0x3A4A66))])
            } else {
                phase = .stageClear
                let next = GameStage(rawValue: stage.rawValue + 1)!
                showOverlay(title: "STAGE CLEAR!",
                            titleColor: UIColor(hex: 0xFFE9A8),
                            info: "\(stage.displayName) complete — \(next.displayName) unlocked!",
                            buttons: [("▶  NEXT STAGE", "btn_next_stage", UIColor(hex: 0x2E7D5B)),
                                      ("MENU", "btn_menu", UIColor(hex: 0x3A4A66))])
            }
            return
        }
        phase = .intermission
        gems += 5 + wave
        hud.setGems(gems)
        upgradePanel.show(stats: stats, gems: gems)
    }

    /// Advances to the next stage: fresh themed background, full repair,
    /// same heroes / upgrades / gems — the run rolls on.
    private func nextStage() {
        guard let next = GameStage(rawValue: stage.rawValue + 1) else { return }
        stage = next
        overlayNode?.removeFromParent()
        overlayNode = nil
        clearField()
        trainHP = stats.maxTrainHP
        hud.setTrainHP(current: trainHP, max: stats.maxTrainHP)
        hud.showBossBar(false)
        background.removeFromParent()
        background = ParallaxBackground(size: size, stage: stage, lowGraphics: lowGraphics)
        background.zPosition = -10
        background.speed = isGamePaused ? 0 : 1
        addChild(background)
        backgroundColor = background.theme.skyTop
        startWave(1)
    }

    /// Victory follow-up: keep riding Stage 3 with endless escalating waves.
    private func startEndless() {
        endlessMode = true
        overlayNode?.removeFromParent()
        overlayNode = nil
        startWave(wave + 1)
    }

    /// Removes every enemy, projectile and web line from the field.
    private func clearField() {
        for spider in spiders { spider.removeFromParent() }
        spiders.removeAll()
        for entry in webLines { entry.line.removeFromParent() }
        webLines.removeAll()
        for bullet in bullets { bullet.node.removeFromParent() }
        bullets.removeAll()
        for blob in venomBlobs { blob.node.removeFromParent() }
        venomBlobs.removeAll()
        boss?.removeFromParent()
        boss = nil
    }

    private func buyUpgrade(_ kind: UpgradeKind) {
        let level = stats.level(of: kind)
        guard level < kind.maxLevel else { return }
        let cost = kind.cost(fromLevel: level)
        guard gems >= cost else { return }
        gems -= cost
        stats.apply(kind)
        if kind == .armor {
            trainHP = min(stats.maxTrainHP, trainHP + 40)
        }
        if kind == .turret { train.setTurretOwned(true) }
        hud.setGems(gems)
        hud.setTrainHP(current: trainHP, max: stats.maxTrainHP)
        upgradePanel.refresh(stats: stats, gems: gems)
    }

    // MARK: Pause / game over / restart

    private func pauseGame() {
        guard phase != .gameOver, !isGamePaused else { return }
        isGamePaused = true
        worldNode.speed = 0
        background.speed = 0
        showOverlay(title: "PAUSED", titleColor: UIColor(hex: 0xEAF1FF),
                    info: "Wave \(wave) — the spiders wait for no one.",
                    buttons: [("▶  RESUME", "btn_resume", UIColor(hex: 0x2E7D5B)),
                              ("↻  RESTART", "btn_restart", UIColor(hex: 0x8A5A2E)),
                              ("QUIT TO MENU", "btn_menu", UIColor(hex: 0x3A4A66))])
    }

    private func resumeGame() {
        isGamePaused = false
        worldNode.speed = 1
        background.speed = 1
        overlayNode?.removeFromParent()
        overlayNode = nil
    }

    private func gameOver() {
        phase = .gameOver
        trainHP = 0
        hud.setTrainHP(current: 0, max: stats.maxTrainHP)
        Effects.explosion(at: CGPoint(x: 640, y: 300), in: worldNode)
        shake(magnitude: 12, duration: 0.6)
        run(SKAction.sequence([
            SKAction.wait(forDuration: 0.9),
            SKAction.run { [weak self] in
                self?.showOverlay(title: "THE TRAIN HAS FALLEN",
                                  titleColor: UIColor(hex: 0xFF9A8A),
                                  info: "\(self?.stage.displayName ?? "") — survived to Wave \(self?.wave ?? 0)  •  💎 \(self?.gems ?? 0)",
                                  buttons: [("↻  PLAY AGAIN", "btn_restart", UIColor(hex: 0x2E7D5B)),
                                            ("MENU", "btn_menu", UIColor(hex: 0x3A4A66))])
            }
        ]))
    }

    private func showOverlay(title: String, titleColor: UIColor, info: String,
                             buttons: [(String, String, UIColor)]) {
        overlayNode?.removeFromParent()
        let overlay = SKNode()
        overlay.zPosition = 210
        let dim = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.55), size: size)
        dim.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(dim)
        // Taller panels when there are more than two buttons (pause menu).
        let extraHeight = CGFloat(max(0, buttons.count - 2)) * 76
        let panel = UIBuilder.panel(size: CGSize(width: 540, height: 330 + extraHeight),
                                    fill: UIColor(hex: 0x1B2436), alpha: 0.97)
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(panel)
        let titleLabel = UIBuilder.label(title, size: 31, color: titleColor)
        titleLabel.position = CGPoint(x: 0, y: 104 + extraHeight / 2)
        panel.addChild(titleLabel)
        let infoLabel = UIBuilder.label(info, size: 20, color: UIColor(hex: 0xEAF1FF), bold: false)
        infoLabel.position = CGPoint(x: 0, y: 56 + extraHeight / 2)
        panel.addChild(infoLabel)
        for (index, button) in buttons.enumerated() {
            let node = UIBuilder.button(title: button.0, size: CGSize(width: 280, height: 56),
                                        fill: button.2, name: button.1, fontSize: 22)
            node.position = CGPoint(x: 0, y: -18 - CGFloat(index) * 72)
            panel.addChild(node)
        }
        overlay.alpha = 0
        overlay.run(SKAction.fadeIn(withDuration: 0.3))
        addChild(overlay)
        overlayNode = overlay
    }

    private func restartGame() {
        overlayNode?.removeFromParent()
        overlayNode = nil
        isGamePaused = false
        worldNode.speed = 1
        background.speed = 1
        clearField()
        hud.showBossBar(false)
        stats = PlayerStats()
        train.setTurretOwned(false)
        gems = 0
        endlessMode = false
        trainHP = stats.maxTrainHP
        isTouching = false
        hud.setGems(0)
        hud.setTrainHP(current: trainHP, max: stats.maxTrainHP)
        startWave(1)
    }

    // MARK: Screen shake

    private func shake(magnitude: CGFloat, duration: Double) {
        guard screenShakeEnabled else { return }
        if duration >= shakeDuration || shakeTime <= 0 {
            shakeMagnitude = magnitude
            shakeDuration = duration
            shakeTime = duration
        }
    }

    private func updateShake(dt: Double) {
        if shakeTime > 0 {
            shakeTime -= dt
            let fraction = CGFloat(max(0, shakeTime / shakeDuration))
            let m = shakeMagnitude * fraction
            let offset = CGPoint(x: CGFloat.random(in: -m...m), y: CGFloat.random(in: -m...m))
            worldNode.position = offset
            background.position = CGPoint(x: offset.x * 0.35, y: offset.y * 0.35)
            if shakeTime <= 0 {
                worldNode.position = .zero
                background.position = .zero
            }
        }
    }
}

private extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        hypot(x - other.x, y - other.y)
    }
}
