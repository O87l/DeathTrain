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
    /// Train + heroes live in this group (v3): on a boss wave the whole group
    /// surges +190pt right so the Death Spider can chase from behind.
    /// worldNode's own position stays owned by the screen shake.
    private let trainGroup = SKNode()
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
        /// Cannon shells only: shove applied on hit (spiders 26pt, boss ~30%).
        var knockback: CGFloat = 0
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

    // Weapon drops (v3): the player's equipped special weapon and the one
    // live golden crate pickup magneting toward him.
    private var currentWeapon: WeaponKind = .rifle
    private var weaponPickup: SKNode?
    private var weaponPickupKind: WeaponKind = .rifle
    private var weaponPickupAge: Double = 0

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
        trainGroup.addChild(train)
        worldNode.addChild(trainGroup)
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
            trainGroup.addChild(hero)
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
        // v3: the boss comes from BEHIND. It spawns off the left edge flipped,
        // so its face/boiler front points right, toward the wagon's rear.
        b.position = CGPoint(x: -320, y: 336)
        b.xScale = -1
        b.zPosition = 5
        worldNode.addChild(b)
        boss = b
        AudioEngine.shared.roar()
        hud.showBossBar(true)
        hud.setBossHP(fraction: 1)
        // The train surges ahead to open up the chase space behind it.
        trainGroup.removeAction(forKey: "bossShift")
        let shift = SKAction.moveTo(x: 190, duration: 1.6)
        shift.timingMode = .easeInEaseOut
        trainGroup.run(shift, withKey: "bossShift")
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
        // Minions still pour in from the front (right), even though their
        // master now chases from behind.
        let spider = SpiderNode(kind: .crawler, hp: waveSpiderHP * 0.8, speed: waveSpiderSpeed + 6)
        spider.position = CGPoint(x: 1420 + CGFloat.random(in: 0...120), y: GameScene.spiderGroundY)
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
        let sub = UIBuilder.label(isBoss ? "The Death Spider is chasing you from behind!" : "\(stage.displayName) — defend the train!",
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
        updateWeaponPickup(dt: dt)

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
                    // biteX is kept in train space; convert the landing spot.
                    spider.biteX = min(786, max(170, spider.position.x - trainGroup.position.x))
                    spider.state = .crawling
                    spider.setShadowVisible(true)
                }
            case .crawling:
                // The bite line rides with the train group (boss-wave surge).
                let biteLine = spider.biteX + trainGroup.position.x
                if spider.kind == .spitter && spider.position.x <= spider.stopX {
                    spider.state = .ranged
                } else if spider.position.x > biteLine + 1 {
                    spider.position.x -= spider.moveSpeed * fdt
                    if spider.kind == .speeder {
                        // Weave up and down while charging in
                        spider.zigzagPhase += dt * 9
                        spider.position.y = GameScene.spiderGroundY + CGFloat(sin(spider.zigzagPhase)) * 9
                    }
                    if spider.position.x <= biteLine {
                        spider.position.x = biteLine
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
                // If the train surged or slid away (boss chase), the spider
                // walks back into biting range instead of chewing thin air.
                if spider.position.x > spider.biteX + trainGroup.position.x + 30 {
                    spider.state = .crawling
                } else {
                    spider.biteTimer += dt
                    if spider.biteTimer >= 0.6 {
                        spider.biteTimer = 0
                        damageTrain(spider.biteDamage)
                    }
                }
            }
        }
    }

    /// The v3 chase: the flipped boss enters from the left, hovers behind the
    /// wagon (its boiler front ~50pt off the wagon's rear), lunges in to bite,
    /// then falls back. Sustained fire shoves it backwards (knockbackOffset);
    /// below 35% HP it enrages — faster lunges, fiercer eyes.
    private func updateBoss(dt: Double) {
        guard let boss = boss else { return }
        let fdt = CGFloat(dt)
        let shift = trainGroup.position.x
        // Sustained fire shoves the chaser back; it claws the distance back.
        boss.knockbackOffset = min(0, boss.knockbackOffset + (boss.enraged ? 30 : 20) * fdt)
        // Hover point: the flipped front (~198pt right of the boss centre)
        // sits just behind the wagon's rear edge (x=112 in train space).
        let hoverX = shift - 135 + boss.knockbackOffset
        if !boss.enraged && boss.hpFraction < 0.35 {
            boss.setEnraged()
            AudioEngine.shared.roar()
        }
        switch boss.chaseState {
        case .entering:
            boss.position.x += 150 * fdt
            if boss.position.x >= hoverX {
                boss.position.x = hoverX
                boss.chaseState = .hovering
                boss.lungeTimer = Double.random(in: 3.5...5.0)
            }
        case .hovering:
            // Drift back to the hover point (this is where knockback shows),
            // bobbing via the body's own idle action, counting down to a lunge.
            let dx = hoverX - boss.position.x
            let step = 95 * fdt
            boss.position.x += abs(dx) < step ? dx : (dx > 0 ? step : -step)
            boss.lungeTimer -= dt
            if boss.lungeTimer <= 0 { boss.chaseState = .lunging }
        case .lunging:
            boss.position.x += 265 * fdt
            if boss.position.x + 198 >= 112 + shift - 4 {
                damageTrain(boss.biteDamage)
                shake(magnitude: 4, duration: 0.25)
                boss.chaseState = .retreating
            }
        case .retreating:
            boss.position.x -= 130 * fdt
            if boss.position.x <= hoverX + 4 {
                boss.chaseState = .hovering
                boss.lungeTimer = boss.enraged ? Double.random(in: 2.2...3.2)
                                              : Double.random(in: 3.5...5.0)
            }
        }
        if boss.chaseState != .entering {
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
        let targetX = CGFloat.random(in: 240...740) + trainGroup.position.x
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
        // Positions are compared in scene space (the train group may be
        // shifted right during a boss chase).
        playerCooldown -= dt
        if isTouching, let hero = heroes.first {
            let heroPos = hero.convert(CGPoint.zero, to: self)
            let angle = atan2(touchPoint.y - heroPos.y, touchPoint.x - heroPos.x)
            hero.aim(angle: angle)
            if playerCooldown <= 0 {
                playerCooldown = (1.0 / stats.fireRate) * currentWeapon.intervalMultiplier
                firePlayerWeapon(from: hero, angle: angle)
            }
        }
        // Helper heroes: auto-fire at the nearest enemy, slower rate.
        for i in 1..<heroes.count {
            helperCooldowns[i] -= dt
            guard helperCooldowns[i] <= 0 else { continue }
            let hero = heroes[i]
            let heroPos = hero.convert(CGPoint.zero, to: worldNode)
            guard let target = nearestEnemyPosition(to: heroPos, maxRange: 980) else { continue }
            helperCooldowns[i] = (1.0 / stats.helperFireRate) * Double.random(in: 0.9...1.15)
            let angle = atan2(target.y - heroPos.y, target.x - heroPos.x)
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
            let base = train.convert(TrainNode.turretBasePos, to: worldNode)
            if let target = nearestEnemyPosition(to: base, maxRange: 1050) {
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

    /// Fires the player's currently equipped weapon (v3 drops). Weapon
    /// multipliers stack on the upgrade stats; helpers never use these.
    private func firePlayerWeapon(from hero: HeroNode, angle: CGFloat) {
        let muzzle = hero.muzzlePosition(in: worldNode)
        AudioEngine.shared.shot()
        hero.playRecoil()
        Effects.muzzleFlash(at: muzzle, angle: angle, in: worldNode)
        let baseDamage = stats.rifleDamage
        switch currentWeapon {
        case .rifle:
            fireBullet(from: muzzle, angle: angle, damage: baseDamage)
        case .scatter:
            // Five pellets fanned across ±0.16 rad
            for i in 0..<5 {
                let spread = -0.16 + 0.32 * CGFloat(i) / 4 + CGFloat.random(in: -0.02...0.02)
                fireBullet(from: muzzle, angle: angle + spread,
                           damage: baseDamage * currentWeapon.damageMultiplier,
                           speed: 1080, size: CGSize(width: 26, height: 6), glowSize: 22)
            }
        case .rapid:
            fireBullet(from: muzzle, angle: angle,
                       damage: baseDamage * currentWeapon.damageMultiplier)
        case .cannon:
            fireBullet(from: muzzle, angle: angle,
                       damage: baseDamage * currentWeapon.damageMultiplier,
                       speed: 780, size: CGSize(width: 46, height: 14),
                       glowColor: UIColor(hex: 0xFF9A3D), glowKey: "explosion",
                       glowSize: 56, knockback: 26)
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

    private func fireBullet(from start: CGPoint, angle: CGFloat, damage: Double,
                            speed: CGFloat = 950,
                            size bulletSize: CGSize = CGSize(width: 34, height: 8),
                            glowColor: UIColor = UIColor(hex: 0xFFC46B), glowKey: String = "warm",
                            glowSize: CGFloat = 30, knockback: CGFloat = 0) {
        let node = SKSpriteNode(texture: TextureFactory.tracer())
        node.size = bulletSize
        node.position = start
        node.zRotation = angle
        node.zPosition = 20
        node.blendMode = .add
        // Additive glow halo around the tracer
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: glowColor, key: glowKey))
        glow.size = CGSize(width: glowSize, height: glowSize)
        glow.blendMode = .add
        glow.alpha = 0.65
        glow.zPosition = -1
        node.addChild(glow)
        worldNode.addChild(node)
        bullets.append(Bullet(node: node,
                              velocity: CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed),
                              damage: damage, traveled: 0, knockback: knockback))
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
                Effects.bloodBurst(at: pos, in: worldNode)
                AudioEngine.shared.hit()
                // Sustained fire shoves the chaser back; heavy shells and
                // heavy damage shove hardest. Capped so it stays on screen.
                let push = max(bullet.knockback * 0.3, CGFloat(bullet.damage) * 0.22)
                boss.knockbackOffset = max(-120, boss.knockbackOffset - push)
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
                        Effects.bloodBurst(at: pos, in: worldNode)
                        AudioEngine.shared.hit()
                        if bullet.knockback > 0 {
                            // Cannon shells blast spiders back (tanks are rooted)
                            spider.position.x += bullet.knockback
                            if spider.state == .biting { spider.state = .crawling }
                        }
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
        Effects.bloodBurst(at: spider.position, in: worldNode, intensity: 1.8)
        Effects.soulWisps(at: spider.position, in: worldNode)
        AudioEngine.shared.death()
        dropGem(at: spider.position, value: spider.gemValue)
        maybeDropWeapon(from: spider)
        spider.removeFromParent()
    }

    private func killBoss() {
        guard let boss = boss else { return }
        Effects.explosion(at: boss.position, in: worldNode)
        Effects.bloodBurst(at: boss.position, in: worldNode, intensity: 2.5)
        Effects.soulWisps(at: boss.position, in: worldNode)
        AudioEngine.shared.death()
        shake(magnitude: 9, duration: 0.5)
        dropGem(at: boss.position, value: 60)
        boss.removeFromParent()
        self.boss = nil
        hud.showBossBar(false)
        // The chase is over: the train eases back to its normal position.
        trainGroup.removeAction(forKey: "bossShift")
        let back = SKAction.moveTo(x: 0, duration: 1.2)
        back.timingMode = .easeInEaseOut
        trainGroup.run(back, withKey: "bossShift")
    }

    // MARK: Weapon drops

    /// On a spider's death: 10% chance (tanks always) to drop a golden weapon
    /// crate — max one alive at a time.
    private func maybeDropWeapon(from spider: SpiderNode) {
        guard weaponPickup == nil else { return }
        let chance = spider.kind == .tank ? 1.0 : 0.10
        guard Double.random(in: 0..<1) < chance else { return }
        let kind = [WeaponKind.scatter, .rapid, .cannon].randomElement()!
        weaponPickupKind = kind
        weaponPickupAge = 0
        let pickup = buildWeaponPickup(kind: kind)
        pickup.position = CGPoint(x: spider.position.x, y: max(spider.position.y, 250))
        pickup.zPosition = 60
        worldNode.addChild(pickup)
        weaponPickup = pickup
    }

    /// A glowing golden crate with a per-weapon gun silhouette and name label.
    private func buildWeaponPickup(kind: WeaponKind) -> SKNode {
        let node = SKNode()
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        glow.size = CGSize(width: 120, height: 120)
        glow.blendMode = .add
        glow.alpha = 0.55
        glow.zPosition = -1
        node.addChild(glow)
        let pulse = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.3, duration: 0.6),
            SKAction.fadeAlpha(to: 0.6, duration: 0.6)
        ])
        glow.run(SKAction.repeatForever(pulse))
        let inner = SKNode()
        node.addChild(inner)
        let crate = SKShapeNode(rectOf: CGSize(width: 56, height: 40), cornerRadius: 6)
        crate.fillColor = UIColor(hex: 0x8A6A1F)
        crate.strokeColor = Palette.brassLight
        crate.lineWidth = 2.5
        inner.addChild(crate)
        // Gun silhouette: barrel count/length differs per weapon
        let path = CGMutablePath()
        switch kind {
        case .scatter:   // twin barrels
            path.addRect(CGRect(x: -20, y: 2, width: 38, height: 4))
            path.addRect(CGRect(x: -20, y: -4, width: 38, height: 4))
            path.addRect(CGRect(x: -25, y: -3, width: 8, height: 8))
        case .rapid:     // long barrel + box magazine
            path.addRect(CGRect(x: -22, y: 0, width: 44, height: 4))
            path.addRect(CGRect(x: 2, y: -10, width: 5, height: 10))
            path.addRect(CGRect(x: -25, y: -2, width: 7, height: 7))
        case .cannon:    // one fat barrel
            path.addRect(CGRect(x: -20, y: -3, width: 36, height: 9))
            path.addRect(CGRect(x: -26, y: -4, width: 8, height: 11))
        case .rifle:
            path.addRect(CGRect(x: -20, y: 0, width: 38, height: 4))
        }
        let gun = SKShapeNode(path: path)
        gun.fillColor = UIColor(hex: 0x2B2118)
        gun.strokeColor = .clear
        gun.position = CGPoint(x: 0, y: 2)
        gun.zPosition = 1
        inner.addChild(gun)
        let label = UIBuilder.label(kind.displayName, size: 15, color: UIColor(hex: 0xFFE9A8))
        label.position = CGPoint(x: 0, y: 36)
        inner.addChild(label)
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 6, duration: 0.7),
            SKAction.moveBy(x: 0, y: -6, duration: 0.7)
        ])
        bob.timingMode = .easeInEaseOut
        inner.run(SKAction.repeatForever(bob))
        return node
    }

    /// After a short pause the crate magnets to the player hero; on arrival
    /// the weapon equips (replacing the current one) with a banner + sounds.
    private func updateWeaponPickup(dt: Double) {
        guard let pickup = weaponPickup, let hero = heroes.first else { return }
        weaponPickupAge += dt
        guard weaponPickupAge > 0.7 else { return }
        let target = hero.convert(CGPoint.zero, to: worldNode)
        let pos = pickup.position
        let dx = target.x - pos.x
        let dy = target.y - pos.y
        let dist = hypot(dx, dy)
        if dist < 42 {
            pickup.removeFromParent()
            weaponPickup = nil
            equipWeapon(weaponPickupKind)
            return
        }
        let step = min(540 * CGFloat(dt), dist)
        pickup.position = CGPoint(x: pos.x + dx / dist * step, y: pos.y + dy / dist * step)
    }

    private func equipWeapon(_ kind: WeaponKind) {
        currentWeapon = kind
        hud.setWeapon(kind.displayName)
        AudioEngine.shared.gem()
        AudioEngine.shared.click()
        showWeaponBanner(kind)
    }

    /// Center banner announcing the new weapon (same pattern as wave banners).
    private func showWeaponBanner(_ kind: WeaponKind) {
        let banner = SKNode()
        banner.zPosition = 150
        banner.position = CGPoint(x: size.width / 2, y: size.height / 2 + 40)
        let title = UIBuilder.label("\(kind.displayName)!", size: 40, color: UIColor(hex: 0xFFE9A8))
        banner.addChild(title)
        banner.alpha = 0
        banner.setScale(0.85)
        addChild(banner)
        banner.run(SKAction.sequence([
            SKAction.group([SKAction.fadeIn(withDuration: 0.25), SKAction.scale(to: 1.0, duration: 0.25)]),
            SKAction.wait(forDuration: 0.9),
            SKAction.fadeOut(withDuration: 0.35),
            SKAction.removeFromParent()
        ]))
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
        trainGroup.removeAllActions()
        trainGroup.position = .zero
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
        weaponPickup?.removeFromParent()
        weaponPickup = nil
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
        trainGroup.removeAllActions()
        trainGroup.position = .zero
        currentWeapon = .rifle
        hud.setWeapon(WeaponKind.rifle.displayName)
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
