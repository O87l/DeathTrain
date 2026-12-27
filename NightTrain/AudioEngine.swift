import AVFoundation
import UIKit

/// Central audio: one looping music player plus small rotating pools of
/// one-shot SFX players (shot / hit / gem / death / roar / click).
/// All files live in the app bundle under Audio/ and are generated
/// procedurally (see the v2.1 notes in README.md) — no third-party assets.
///
/// Settings are read from UserDefaults (the `deathTrain.*` namespace shared
/// with GameStore) and can be re-applied live with `applySettings()` whenever
/// the Options screen changes them.
final class AudioEngine {

    static let shared = AudioEngine()

    /// UserDefaults keys shared with GameStore / GameSettings.
    enum Keys {
        static let musicOn = "deathTrain.musicOn"
        static let musicVolume = "deathTrain.musicVolume"
        static let sfxOn = "deathTrain.sfxOn"
        static let sfxVolume = "deathTrain.sfxVolume"
        static let hapticsOn = "deathTrain.hapticsOn"
        static let screenShake = "deathTrain.screenShake"
        static let graphicsQuality = "deathTrain.graphicsQuality" // 0 = High, 1 = Low
    }

    private(set) var musicOn = true
    private(set) var musicVolume: Float = 0.7
    private(set) var sfxOn = true
    private(set) var sfxVolume: Float = 0.9

    private var musicPlayer: AVAudioPlayer?
    private var pools: [String: [AVAudioPlayer]] = [:]
    private var poolIndex: [String: Int] = [:]
    private var lastShotTime: TimeInterval = 0

    private init() {
        loadSettings()
        preparePlayers()
    }

    // MARK: - Settings

    private func loadSettings() {
        let defaults = UserDefaults.standard
        musicOn = defaults.object(forKey: Keys.musicOn) == nil
            ? true : defaults.bool(forKey: Keys.musicOn)
        musicVolume = defaults.object(forKey: Keys.musicVolume) == nil
            ? 0.7 : defaults.float(forKey: Keys.musicVolume)
        sfxOn = defaults.object(forKey: Keys.sfxOn) == nil
            ? true : defaults.bool(forKey: Keys.sfxOn)
        sfxVolume = defaults.object(forKey: Keys.sfxVolume) == nil
            ? 0.9 : defaults.float(forKey: Keys.sfxVolume)
    }

    /// Re-reads the persisted settings and applies them immediately:
    /// music starts/stops and every volume follows the sliders.
    func applySettings() {
        loadSettings()
        if let musicPlayer = musicPlayer {
            musicPlayer.volume = musicVolume
            if musicOn {
                if !musicPlayer.isPlaying { musicPlayer.play() }
            } else {
                musicPlayer.pause()
            }
        }
    }

    // MARK: - Players

    private func preparePlayers() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        if let url = Bundle.main.url(forResource: "music", withExtension: "m4a"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = -1
            player.volume = musicVolume
            player.prepareToPlay()
            musicPlayer = player
        }
        pools["shot"] = makePool(name: "shot", count: 4)
        pools["hit"] = makePool(name: "hit", count: 4)
        pools["gem"] = makePool(name: "gem", count: 3)
        pools["death"] = makePool(name: "death", count: 3)
        pools["roar"] = makePool(name: "roar", count: 1)
        pools["click"] = makePool(name: "click", count: 2)
        pools["win"] = makePool(name: "win", count: 1)
        pools["lose"] = makePool(name: "lose", count: 1)
    }

    private func makePool(name: String, count: Int) -> [AVAudioPlayer] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return [] }
        return (0..<count).compactMap { _ in
            let player = try? AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            return player
        }
    }

    /// Starts the menu music (called when the app shell appears).
    func startMusic() {
        guard let musicPlayer = musicPlayer else { return }
        musicPlayer.volume = musicVolume
        if musicOn && !musicPlayer.isPlaying {
            musicPlayer.play()
        }
    }

    // MARK: - SFX

    private func play(_ key: String) {
        guard sfxOn, let pool = pools[key], !pool.isEmpty else { return }
        let index = poolIndex[key, default: 0]
        let player = pool[index % pool.count]
        poolIndex[key] = index + 1
        player.volume = sfxVolume
        player.currentTime = 0
        player.play()
    }

    /// Rifle fire — throttled to ~12/sec so auto-fire doesn't stack up.
    func shot() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastShotTime >= 1.0 / 12.0 else { return }
        lastShotTime = now
        play("shot")
    }

    func hit() { play("hit") }
    func gem() { play("gem") }
    func death() { play("death") }
    func roar() { play("roar") }
    func click() { play("click") }
    func win() { play("win") }
    func lose() { play("lose") }
}

/// Non-audio persisted settings read by the SpriteKit side.
enum GameSettings {
    /// True when Options → Graphics is set to Low.
    static var lowGraphics: Bool {
        UserDefaults.standard.integer(forKey: AudioEngine.Keys.graphicsQuality) == 1
    }

    /// Screen shake toggle (defaults to on).
    static var screenShakeEnabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: AudioEngine.Keys.screenShake) == nil
            ? true : defaults.bool(forKey: AudioEngine.Keys.screenShake)
    }
}

/// Tiny haptics helper — every call is gated by the Options toggle.
enum Haptics {
    static var enabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: AudioEngine.Keys.hapticsOn) == nil
            ? true : defaults.bool(forKey: AudioEngine.Keys.hapticsOn)
    }

    /// Stronger buzz: the train took damage.
    static func impact() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// Light tick: menu button taps.
    static func tap() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
