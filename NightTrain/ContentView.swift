import SwiftUI
import SpriteKit

/// Shared state between the SwiftUI shell (menus) and the SpriteKit game.
/// Team colors, player name, stage progress, options, friends and the best
/// wave all persist in UserDefaults under the `deathTrain.*` namespace.
final class GameStore: ObservableObject {
    enum Screen { case mainMenu, lobby, online, options, howToPlay, playing }
    @Published var screen: Screen = .mainMenu
    /// Fur color per hero slot; slot 0 is the player. Count = team size (1–4).
    @Published var teamColors: [HeroColor] = [.slateBlue, .sageGreen, .violet, .mauve]
    @Published var playerName: String = ""
    @Published var selectedStage: GameStage = .pineForest
    @Published var unlockedStage: GameStage = .pineForest
    /// Incremented for every new run so SpriteView builds a fresh scene.
    @Published var session: Int = 0
    /// Highest continuous wave ever reached (stage 1 = 1–5, stage 2 = 6–10…).
    @Published var bestWave: Int = 0

    // Options (mirrored to UserDefaults by saveSettings())
    @Published var musicOn = true
    @Published var musicVolume: Double = 0.7
    @Published var sfxOn = true
    @Published var sfxVolume: Double = 0.9
    @Published var hapticsOn = true
    @Published var screenShakeOn = true
    @Published var graphicsLow = false

    // Online front-end: own invite code + locally stored friends.
    /// Entries are "CODE" or "CODE\tName".
    @Published var friends: [String] = []
    private(set) var inviteSuffix: String = ""

    /// The player's shareable invite code, e.g. "DT-K7X2P9".
    var inviteCode: String { "DT-" + inviteSuffix }

    private enum Keys {
        static let teamColors = "deathTrain.teamColors"
        static let playerName = "deathTrain.playerName"
        static let unlockedStage = "deathTrain.unlockedStage"
        static let selectedStage = "deathTrain.selectedStage"
        static let bestWave = "deathTrain.bestWave"
        static let friends = "deathTrain.friends"
        static let inviteSuffix = "deathTrain.inviteSuffix"
    }

    init() {
        let defaults = UserDefaults.standard
        if let raw = defaults.array(forKey: Keys.teamColors) as? [Int], !raw.isEmpty {
            let loaded = raw.prefix(4).compactMap { HeroColor(rawValue: $0) }
            if !loaded.isEmpty { teamColors = loaded }
        }
        playerName = defaults.string(forKey: Keys.playerName) ?? ""
        unlockedStage = GameStage(rawValue: defaults.integer(forKey: Keys.unlockedStage)) ?? .pineForest
        let savedStage = GameStage(rawValue: defaults.integer(forKey: Keys.selectedStage)) ?? .pineForest
        selectedStage = savedStage.rawValue <= unlockedStage.rawValue ? savedStage : unlockedStage
        bestWave = defaults.integer(forKey: Keys.bestWave)
        friends = defaults.stringArray(forKey: Keys.friends) ?? []

        if let savedSuffix = defaults.string(forKey: Keys.inviteSuffix), !savedSuffix.isEmpty {
            inviteSuffix = savedSuffix
        } else {
            let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
            inviteSuffix = String((0..<6).map { _ in alphabet.randomElement()! })
            defaults.set(inviteSuffix, forKey: Keys.inviteSuffix)
        }

        musicOn = defaults.object(forKey: AudioEngine.Keys.musicOn) == nil
            ? true : defaults.bool(forKey: AudioEngine.Keys.musicOn)
        musicVolume = defaults.object(forKey: AudioEngine.Keys.musicVolume) == nil
            ? 0.7 : Double(defaults.float(forKey: AudioEngine.Keys.musicVolume))
        sfxOn = defaults.object(forKey: AudioEngine.Keys.sfxOn) == nil
            ? true : defaults.bool(forKey: AudioEngine.Keys.sfxOn)
        sfxVolume = defaults.object(forKey: AudioEngine.Keys.sfxVolume) == nil
            ? 0.9 : Double(defaults.float(forKey: AudioEngine.Keys.sfxVolume))
        hapticsOn = defaults.object(forKey: AudioEngine.Keys.hapticsOn) == nil
            ? true : defaults.bool(forKey: AudioEngine.Keys.hapticsOn)
        screenShakeOn = defaults.object(forKey: AudioEngine.Keys.screenShake) == nil
            ? true : defaults.bool(forKey: AudioEngine.Keys.screenShake)
        graphicsLow = defaults.integer(forKey: AudioEngine.Keys.graphicsQuality) == 1
    }

    // MARK: - Lobby profile

    func setTeamSize(_ size: Int) {
        let clamped = min(4, max(1, size))
        while teamColors.count < clamped {
            let next = HeroColor.allCases.first { !teamColors.contains($0) } ?? .slateBlue
            teamColors.append(next)
        }
        while teamColors.count > clamped { teamColors.removeLast() }
        saveProfile()
    }

    func setColor(_ color: HeroColor, forSlot slot: Int) {
        guard teamColors.indices.contains(slot) else { return }
        teamColors[slot] = color
        saveProfile()
    }

    func selectStage(_ stage: GameStage) {
        guard stage.rawValue <= unlockedStage.rawValue else { return }
        selectedStage = stage
        saveProfile()
    }

    /// Called when a stage's boss falls: unlocks the following stage.
    func unlockStage(after cleared: GameStage) {
        let nextRaw = cleared.rawValue + 1
        if nextRaw <= GameStage.doorsArchives.rawValue, nextRaw > unlockedStage.rawValue {
            unlockedStage = GameStage(rawValue: nextRaw) ?? unlockedStage
            saveProfile()
        }
    }

    func saveProfile() {
        let defaults = UserDefaults.standard
        defaults.set(teamColors.map { $0.rawValue }, forKey: Keys.teamColors)
        defaults.set(playerName, forKey: Keys.playerName)
        defaults.set(unlockedStage.rawValue, forKey: Keys.unlockedStage)
        defaults.set(selectedStage.rawValue, forKey: Keys.selectedStage)
    }

    // MARK: - Progress

    /// Persists the best wave whenever a run pushes past it.
    func recordWave(_ wave: Int) {
        guard wave > bestWave else { return }
        bestWave = wave
        UserDefaults.standard.set(wave, forKey: Keys.bestWave)
    }

    /// Options → Reset Progress: stage unlocks + best wave cleared;
    /// name, colors, friends and settings are kept.
    func resetProgress() {
        unlockedStage = .pineForest
        selectedStage = .pineForest
        bestWave = 0
        UserDefaults.standard.set(0, forKey: Keys.bestWave)
        saveProfile()
    }

    // MARK: - Options

    /// Writes every option to UserDefaults and applies audio live.
    func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(musicOn, forKey: AudioEngine.Keys.musicOn)
        defaults.set(Float(musicVolume), forKey: AudioEngine.Keys.musicVolume)
        defaults.set(sfxOn, forKey: AudioEngine.Keys.sfxOn)
        defaults.set(Float(sfxVolume), forKey: AudioEngine.Keys.sfxVolume)
        defaults.set(hapticsOn, forKey: AudioEngine.Keys.hapticsOn)
        defaults.set(screenShakeOn, forKey: AudioEngine.Keys.screenShake)
        defaults.set(graphicsLow ? 1 : 0, forKey: AudioEngine.Keys.graphicsQuality)
        AudioEngine.shared.applySettings()
    }

    // MARK: - Friends (local list for the Online screen)

    func addFriend(code rawCode: String, name rawName: String) {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty, code != inviteCode else { return }
        guard !friends.contains(where: { friendCode(of: $0) == code }) else { return }
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        friends.append(name.isEmpty ? code : code + "\t" + name)
        saveFriends()
    }

    func removeFriend(_ entry: String) {
        friends.removeAll { $0 == entry }
        saveFriends()
    }

    func friendCode(of entry: String) -> String {
        entry.components(separatedBy: "\t").first ?? entry
    }

    func friendName(of entry: String) -> String? {
        let parts = entry.components(separatedBy: "\t")
        return parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
    }

    private func saveFriends() {
        UserDefaults.standard.set(friends, forKey: Keys.friends)
    }

    // MARK: - Navigation

    func startGame() {
        saveProfile()
        session += 1
        screen = .playing
    }

    func exitToMenu() {
        screen = .mainMenu
    }
}

/// Click sound + light haptic for menu navigation taps.
private enum TapFeedback {
    static func play() {
        AudioEngine.shared.click()
        Haptics.tap()
    }
}

struct ContentView: View {
    @StateObject private var store = GameStore()

    var body: some View {
        ZStack {
            switch store.screen {
            case .mainMenu:
                MainMenuView(store: store)
            case .lobby:
                LobbyView(store: store)
            case .online:
                OnlineView(store: store)
            case .options:
                OptionsView(store: store)
            case .howToPlay:
                HowToPlayView(store: store)
            case .playing:
                GameView(store: store)
            }
        }
        .background(Color(red: 0.03, green: 0.02, blue: 0.08))
        .statusBarHidden(true)
        .onAppear {
            AudioEngine.shared.startMusic()
            if ProcessInfo.processInfo.arguments.contains("-demoAutoplay") { store.startGame() }
        }
    }
}

// MARK: - Game host

private struct GameView: View {
    @ObservedObject var store: GameStore
    @State private var scene: GameScene

    init(store: GameStore) {
        self.store = store
        let gameScene = GameScene(size: CGSize(width: 1334, height: 750))
        gameScene.scaleMode = .aspectFill
        gameScene.teamColors = store.teamColors
        gameScene.playerName = store.playerName
        gameScene.stage = store.selectedStage
        gameScene.lowGraphics = GameSettings.lowGraphics
        gameScene.screenShakeEnabled = GameSettings.screenShakeEnabled
        gameScene.onStageCleared = { cleared in
            DispatchQueue.main.async { store.unlockStage(after: cleared) }
        }
        gameScene.onWaveReached = { wave in
            DispatchQueue.main.async { store.recordWave(wave) }
        }
        gameScene.demoMode = ProcessInfo.processInfo.arguments.contains("-demoAutoplay")
        // Screenshot pipeline: -demoStage N starts the demo on stage N.
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-demoStage"),
           i + 1 < ProcessInfo.processInfo.arguments.count,
           let raw = Int(ProcessInfo.processInfo.arguments[i + 1]),
           let demoStage = GameStage(rawValue: raw) {
            gameScene.stage = demoStage
        }
        gameScene.onExitToMenu = {
            DispatchQueue.main.async { store.exitToMenu() }
        }
        _scene = State(initialValue: gameScene)
    }

    var body: some View {
        SpriteView(scene: scene)
            .ignoresSafeArea()
            .id(store.session)
    }
}

// MARK: - Spooky backdrop (shared by every menu screen)

/// Dark gradient night, a big glowing moon, twinkling stars, spider-web
/// corners, a spider dangling on its thread and slow-drifting mist.
/// Spooky, but cute — like the game itself.
private struct SpookyBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.02, blue: 0.08),
                         Color(red: 0.08, green: 0.05, blue: 0.17),
                         Color(red: 0.11, green: 0.15, blue: 0.22)],
                startPoint: .top, endPoint: .bottom
            )

            StarField()

            // Big moon, top right — pale with a purple-green halo
            Circle()
                .fill(Color(red: 0.93, green: 0.95, blue: 0.86))
                .frame(width: 96, height: 96)
                .shadow(color: Color(red: 0.62, green: 0.45, blue: 0.95).opacity(0.75), radius: 26)
                .shadow(color: Color(red: 0.45, green: 0.95, blue: 0.65).opacity(0.35), radius: 48)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, 30)
                .padding(.trailing, 150)

            MistLayer()

            // Webs in the top corners
            WebCorner()
                .frame(width: 130, height: 130)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            WebCorner(flipped: true)
                .frame(width: 130, height: 130)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)

            // A little spider hanging from the top, swaying gently
            HangingSpider()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.leading, 190)
        }
        .ignoresSafeArea()
    }
}

/// Slow horizontal drift for three soft mist blobs.
private struct MistLayer: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Ellipse()
                    .fill(Color(red: 0.72, green: 0.78, blue: 1.0).opacity(0.055))
                    .frame(width: 430, height: 92)
                    .blur(radius: 28)
                    .offset(x: drift ? CGFloat(70 - i * 55) : CGFloat(-70 + i * 55),
                            y: CGFloat(130 - i * 120))
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

/// A quarter spider web drawn in a corner: spokes + sagging arcs.
private struct WebCorner: View {
    var flipped = false

    var body: some View {
        Canvas { context, size in
            let reach = min(size.width, size.height)
            let style = StrokeStyle(lineWidth: 1.2, lineCap: .round)
            let color = GraphicsContext.Shading.color(.white.opacity(0.17))
            // Spokes
            for step in 0...4 {
                let angle = Double(step) * 22.5 * Double.pi / 180
                var spoke = Path()
                spoke.move(to: CGPoint(x: 0, y: 0))
                spoke.addLine(to: CGPoint(x: cos(angle) * Double(reach),
                                          y: sin(angle) * Double(reach)))
                context.stroke(spoke, with: color, style: style)
            }
            // Arcs, sagging slightly toward the corner like a real web
            for fraction in [0.32, 0.58, 0.84] {
                var arc = Path()
                let steps = 14
                for i in 0...steps {
                    let angle = Double(i) / Double(steps) * 90 * Double.pi / 180
                    let sag = 1 - 0.09 * sin(2 * angle)
                    let r = Double(reach) * fraction * sag
                    let point = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
                    if i == 0 { arc.move(to: point) } else { arc.addLine(to: point) }
                }
                context.stroke(arc, with: color, style: style)
            }
        }
        .scaleEffect(x: flipped ? -1 : 1, y: 1)
    }
}

/// A small spider dangling from the top of the screen, swaying on its thread.
private struct HangingSpider: View {
    @State private var sway = false

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.white.opacity(0.35))
                .frame(width: 1.5, height: 58)
            SpiderGlyph(color: Color(red: 0.15, green: 0.12, blue: 0.22), size: 42)
        }
        .rotationEffect(.degrees(sway ? 4 : -4), anchor: .top)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                sway = true
            }
        }
    }
}

/// A simple spider drawing (legs + body + head + red eyes) used by the
/// hanging decoration and the How to Play legend.
private struct SpiderGlyph: View {
    let color: Color
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            // Legs
            Path { path in
                let center = size / 2
                for side in [-1.0, 1.0] {
                    for i in 0..<4 {
                        let dy = CGFloat(i - 1) * size * 0.13
                        path.move(to: CGPoint(x: center, y: center + dy * 0.4))
                        path.addLine(to: CGPoint(x: center + CGFloat(side) * size * 0.30,
                                                 y: center + dy - size * 0.10))
                        path.addLine(to: CGPoint(x: center + CGFloat(side) * size * 0.48,
                                                 y: center + dy + size * 0.16))
                    }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: size * 0.055, lineCap: .round, lineJoin: .round))
            // Body + head
            Ellipse()
                .fill(color)
                .frame(width: size * 0.52, height: size * 0.62)
            Circle()
                .fill(color)
                .frame(width: size * 0.30, height: size * 0.30)
                .offset(y: -size * 0.34)
            // Eyes
            Circle()
                .fill(Color(red: 1.0, green: 0.35, blue: 0.30))
                .frame(width: size * 0.06, height: size * 0.06)
                .offset(x: -size * 0.07, y: -size * 0.36)
            Circle()
                .fill(Color(red: 1.0, green: 0.35, blue: 0.30))
                .frame(width: size * 0.06, height: size * 0.06)
                .offset(x: size * 0.07, y: -size * 0.36)
        }
        .frame(width: size, height: size)
    }
}

/// Header row for the sub-screens: back-to-menu button + glowing title.
private struct ScreenHeader: View {
    @ObservedObject var store: GameStore
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            Button {
                TapFeedback.play()
                store.screen = .mainMenu
            } label: {
                Text("‹ MENU")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.10)))
                    .overlay(RoundedRectangle(cornerRadius: 9)
                        .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)
            Text(title)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(Color(red: 0.94, green: 0.92, blue: 1.0))
                .shadow(color: Color(red: 0.62, green: 0.45, blue: 0.95).opacity(0.85), radius: 10)
            Spacer()
        }
    }
}

/// Shared dark translucent card styling for the menu screens.
private struct MenuCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.34)))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.32), lineWidth: 1))
    }
}

private extension View {
    func menuCard() -> some View { modifier(MenuCard()) }
}

// MARK: - Main menu

private struct MainMenuView: View {
    @ObservedObject var store: GameStore
    @State private var showQuitConfirm = false
    @State private var fadeOut = false

    var body: some View {
        ZStack {
            SpookyBackdrop()

            HStack(alignment: .center, spacing: 46) {
                titleBlock
                buttonStack
            }
            .padding(.horizontal, 46)

            // Footer
            VStack {
                Spacer()
                HStack {
                    Text("v2.1 • by AbdDev")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(Color(red: 0.55, green: 0.52, blue: 0.72))
                    Spacer()
                }
            }
            .padding(14)

            // Quit fade-out
            Color.black
                .opacity(fadeOut ? 1 : 0)
                .ignoresSafeArea()
        }
        .confirmationDialog("Quit Death Train?", isPresented: $showQuitConfirm, titleVisibility: .visible) {
            Button("Quit", role: .destructive) { quitGame() }
            Button("Stay", role: .cancel) {}
        } message: {
            Text("The spiders will miss you.")
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DEATH TRAIN")
                .font(.system(size: 54, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(colors: [Color.white, Color(red: 0.80, green: 0.72, blue: 1.0)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .shadow(color: Color(red: 0.62, green: 0.45, blue: 0.95).opacity(0.9), radius: 16)
                .shadow(color: Color(red: 0.45, green: 0.95, blue: 0.65).opacity(0.45), radius: 30, y: 8)
            Text("Ride the night train. Blast the spiders. Protect the engine.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))

            HStack(spacing: 14) {
                HeroPreview(color: store.teamColors.first ?? .slateBlue)
                    .frame(width: 150, height: 150)
                    .scaleEffect(0.52)
                    .frame(width: 78, height: 78)
                VStack(alignment: .leading, spacing: 4) {
                    Text("🏆 BEST RUN")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 1.0, green: 0.91, blue: 0.66))
                    if store.bestWave > 0 {
                        Text("Best wave reached: \(store.bestWave)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                    } else {
                        Text("No runs yet — the spiders are waiting…")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    Text("Stages unlocked: \(store.unlockedStage.rawValue + 1) / 3")
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
                }
            }
            .padding(.top, 6)
        }
    }

    private var buttonStack: some View {
        VStack(spacing: 11) {
            menuButton("START", icon: "▶", prominent: true) { store.screen = .lobby }
            menuButton("ONLINE", icon: "🌐") { store.screen = .online }
            menuButton("OPTIONS", icon: "⚙️") { store.screen = .options }
            menuButton("HOW TO PLAY", icon: "📖") { store.screen = .howToPlay }
            menuButton("QUIT", icon: "🚪") { showQuitConfirm = true }
        }
    }

    private func menuButton(_ title: String, icon: String, prominent: Bool = false,
                            action: @escaping () -> Void) -> some View {
        Button {
            TapFeedback.play()
            action()
        } label: {
            HStack(spacing: 12) {
                Text(icon)
                    .font(.system(size: 19))
                    .frame(width: 26)
                Text(title)
                    .font(.system(size: 20, weight: .black, design: .rounded))
                Spacer()
            }
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .frame(width: 292, height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(prominent
                          ? Color(red: 0.44, green: 0.28, blue: 0.80)
                          : Color.white.opacity(0.07))
                    .shadow(color: prominent
                            ? Color(red: 0.62, green: 0.45, blue: 0.95).opacity(0.55)
                            : Color.black.opacity(0.3),
                            radius: prominent ? 14 : 6, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(prominent ? 0.9 : 0.35),
                            lineWidth: prominent ? 1.6 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func quitGame() {
        withAnimation(.easeIn(duration: 0.4)) { fadeOut = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { exit(0) }
    }
}

// MARK: - Lobby (START → set up the run)

private struct LobbyView: View {
    @ObservedObject var store: GameStore
    @State private var selectedSlot: Int = 0

    private static let teamNames = ["", "SOLO", "DUO", "TRIO", "SQUAD"]

    var body: some View {
        ZStack {
            SpookyBackdrop()

            HStack(alignment: .top, spacing: 24) {
                leftColumn
                    .menuCard()
                rightColumn
                    .menuCard()
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 12)
        }
        .onChange(of: store.teamColors.count) { _, newCount in
            if selectedSlot >= newCount { selectedSlot = 0 }
        }
    }

    // Back, title, name, stage select, play
    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 12) {
                Button {
                    TapFeedback.play()
                    store.screen = .mainMenu
                } label: {
                    Text("‹ MENU")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.10)))
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
                Text("DEATH TRAIN")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 0.94, green: 0.92, blue: 1.0))
                    .shadow(color: Color(red: 0.62, green: 0.45, blue: 0.95).opacity(0.8), radius: 8)
            }
            Text("Set up your run — then ride.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))

            Text("YOUR NAME")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))
                .padding(.top, 2)
            TextField("Enter your name", text: $store.playerName)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 12)
                .frame(width: 252, height: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.4), lineWidth: 1))
                .onChange(of: store.playerName) { _, newValue in
                    if newValue.count > 14 {
                        store.playerName = String(newValue.prefix(14))
                    }
                    store.saveProfile()
                }

            Text("STAGE")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))
                .padding(.top, 2)
            ScrollView {
                VStack(spacing: 7) {
                    ForEach(GameStage.allCases, id: \.rawValue) { stage in
                        stageButton(stage)
                    }
                }
            }
            .frame(height: 248)

            Button {
                TapFeedback.play()
                store.startGame()
            } label: {
                Text("▶  PLAY")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .frame(width: 252, height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 15)
                            .fill(Color(red: 0.16, green: 0.45, blue: 0.32))
                            .shadow(color: Color(red: 0.45, green: 0.95, blue: 0.65).opacity(0.35), radius: 10, y: 4)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            Text("Drag on the screen to aim — your hero fires. Spend gems on upgrades between waves, and beware the Death Spider on Wave 5…")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundColor(Color(red: 0.58, green: 0.66, blue: 0.86))
                .frame(maxWidth: 252, alignment: .leading)
        }
    }

    private func stageButton(_ stage: GameStage) -> some View {
        let locked = stage.rawValue > store.unlockedStage.rawValue
        let selected = store.selectedStage == stage
        return Button {
            TapFeedback.play()
            store.selectStage(stage)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(locked ? "🔒 \(stage.displayName)" : stage.displayName)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(locked ? "Clear the previous stage" : stage.subtitle)
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
                }
                Spacer()
                if selected {
                    Text("✓")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(Color(red: 0.49, green: 0.84, blue: 0.49))
                }
            }
            .padding(.horizontal, 12)
            .frame(width: 252, height: 46)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selected ? Color(red: 0.44, green: 0.28, blue: 0.80).opacity(0.35)
                                   : Color.white.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(selected ? Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.8)
                                     : Color.white.opacity(0.15), lineWidth: 1)
            )
            .opacity(locked ? 0.45 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(locked)
    }

    // Team size, hero slots, per-slot color picker
    private var rightColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TEAM")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))
            HStack(spacing: 8) {
                ForEach(1...4, id: \.self) { n in
                    Button {
                        TapFeedback.play()
                        store.setTeamSize(n)
                    } label: {
                        Text(LobbyView.teamNames[n])
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(width: 70, height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: 9)
                                    .fill(store.teamColors.count == n
                                          ? Color(red: 0.44, green: 0.28, blue: 0.80)
                                          : Color.white.opacity(0.10))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Hero slots — tap one, then pick its color below
            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(store.teamColors.enumerated()), id: \.offset) { index, color in
                    slotView(index: index, color: color)
                }
            }
            .padding(.top, 2)

            Text(selectedSlot == 0
                 ? "Your hero — pick a color"
                 : "Teammate \(selectedSlot) — pick a color")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(38), spacing: 10), count: 6), spacing: 10) {
                ForEach(HeroColor.allCases, id: \.rawValue) { color in
                    let isCurrent = store.teamColors.indices.contains(selectedSlot)
                        && store.teamColors[selectedSlot] == color
                    Button {
                        store.setColor(color, forSlot: selectedSlot)
                    } label: {
                        Circle()
                            .fill(color.swiftUIColor)
                            .frame(width: 38, height: 38)
                            .overlay(
                                Circle().stroke(
                                    isCurrent ? Color.white : Color.white.opacity(0.25),
                                    lineWidth: isCurrent ? 3 : 1.5)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
                            .scaleEffect(isCurrent ? 1.1 : 1.0)
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(store.teamColors.indices.contains(selectedSlot)
                 ? store.teamColors[selectedSlot].displayName : "")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
                .frame(height: 16)
        }
    }

    private func slotView(index: Int, color: HeroColor) -> some View {
        let isSelected = selectedSlot == index
        return Button {
            selectedSlot = index
        } label: {
            VStack(spacing: 2) {
                Text(index == 0 ? (store.playerName.isEmpty ? "YOU" : store.playerName) : "CPU \(index)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(index == 0
                                     ? Color(red: 1.0, green: 0.91, blue: 0.66)
                                     : Color(red: 0.66, green: 0.72, blue: 0.92))
                    .lineLimit(1)
                    .frame(width: 78)
                HeroPreview(color: color)
                    .frame(width: 150, height: 150)
                    .scaleEffect(0.5)
                    .frame(width: 75, height: 75)
            }
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color(red: 0.44, green: 0.28, blue: 0.80).opacity(0.30)
                                     : Color.white.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.9)
                                       : Color.white.opacity(0.12),
                            lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Online (front-end)

/// Online front-end: your invite code, a share sheet, and a local friends
/// list. Real matches need Game Center, which arrives with the Apple
/// Developer account — the status line says so, honestly.
private struct OnlineView: View {
    @ObservedObject var store: GameStore
    @State private var friendCode: String = ""
    @State private var friendName: String = ""

    var body: some View {
        ZStack {
            SpookyBackdrop()

            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(store: store, title: "ONLINE")
                HStack(alignment: .top, spacing: 20) {
                    inviteCard
                    friendsCard
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
        }
    }

    private var inviteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("YOUR INVITE CODE")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))
            Text(store.inviteCode)
                .font(.system(size: 32, weight: .black, design: .monospaced))
                .foregroundColor(Color(red: 1.0, green: 0.91, blue: 0.66))
                .shadow(color: Color(red: 0.62, green: 0.45, blue: 0.95).opacity(0.6), radius: 8)
            Text("Friends type this code on their Online screen to add you.")
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))

            ShareLink(item: "🕷 Join me on DEATH TRAIN! My invite code: \(store.inviteCode)") {
                HStack(spacing: 9) {
                    Text("📨")
                    Text("INVITE FRIENDS")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(width: 230, height: 46)
                .background(RoundedRectangle(cornerRadius: 12)
                    .fill(Color(red: 0.44, green: 0.28, blue: 0.80)))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.9), lineWidth: 1))
            }
            .padding(.top, 2)

            HStack(alignment: .top, spacing: 8) {
                Text("🛰")
                Text("Online matches activate with Game Center — coming with the Apple Developer account.")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.91, blue: 0.66))
            }
            .padding(.top, 4)
        }
        .frame(width: 300, alignment: .leading)
        .menuCard()
    }

    private var friendsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ADD A FRIEND")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))
            HStack(spacing: 8) {
                TextField("Friend's code (DT-…)", text: $friendCode)
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.characters)
                    .padding(.horizontal, 10)
                    .frame(width: 190, height: 38)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.10)))
                    .overlay(RoundedRectangle(cornerRadius: 9)
                        .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.4), lineWidth: 1))
                TextField("Name (optional)", text: $friendName)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 10)
                    .frame(width: 150, height: 38)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.10)))
                    .overlay(RoundedRectangle(cornerRadius: 9)
                        .stroke(Color(red: 0.62, green: 0.48, blue: 0.98).opacity(0.4), lineWidth: 1))
                Button {
                    TapFeedback.play()
                    store.addFriend(code: friendCode, name: friendName)
                    friendCode = ""
                    friendName = ""
                } label: {
                    Text("ADD FRIEND")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 9)
                            .fill(Color(red: 0.16, green: 0.45, blue: 0.32)))
                }
                .buttonStyle(.plain)
            }

            Text("FRIENDS (\(store.friends.count))")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.80, green: 0.75, blue: 0.98))
                .padding(.top, 4)
            if store.friends.isEmpty {
                Text("No friends added yet — share your code and grow the crew.")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
            } else {
                ScrollView {
                    VStack(spacing: 7) {
                        ForEach(store.friends, id: \.self) { entry in
                            friendRow(entry)
                        }
                    }
                }
                .frame(maxHeight: 168)
            }
        }
        .frame(width: 520, alignment: .leading)
        .menuCard()
    }

    private func friendRow(_ entry: String) -> some View {
        HStack(spacing: 10) {
            Text("🕷")
            VStack(alignment: .leading, spacing: 0) {
                Text(store.friendName(of: entry) ?? store.friendCode(of: entry))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                if store.friendName(of: entry) != nil {
                    Text(store.friendCode(of: entry))
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
                }
            }
            Spacer()
            Button {
                TapFeedback.play()
                store.removeFriend(entry)
            } label: {
                Text("✕")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.62, blue: 0.55))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.06)))
    }
}

// MARK: - Options

private struct OptionsView: View {
    @ObservedObject var store: GameStore
    @State private var showResetConfirm = false

    var body: some View {
        ZStack {
            SpookyBackdrop()

            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(store: store, title: "OPTIONS")
                VStack(alignment: .leading, spacing: 13) {
                    // Music
                    optionToggleRow(icon: "🎵", title: "MUSIC", isOn: $store.musicOn)
                    volumeRow(value: $store.musicVolume, enabled: store.musicOn)
                    Divider().background(Color.white.opacity(0.14))
                    // SFX
                    optionToggleRow(icon: "🔊", title: "SOUND EFFECTS", isOn: $store.sfxOn)
                    volumeRow(value: $store.sfxVolume, enabled: store.sfxOn)
                    Divider().background(Color.white.opacity(0.14))
                    // Graphics
                    HStack(spacing: 12) {
                        Text("🎨")
                            .frame(width: 26)
                        Text("GRAPHICS")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Spacer()
                        Picker("Graphics", selection: $store.graphicsLow) {
                            Text("High").tag(false)
                            Text("Low").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 190)
                    }
                    Text("Low reduces particles and mist — kinder to older phones.")
                        .font(.system(size: 11.5, weight: .regular, design: .rounded))
                        .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
                        .padding(.leading, 38)
                    Divider().background(Color.white.opacity(0.14))
                    // Feel
                    optionToggleRow(icon: "📳", title: "HAPTICS", isOn: $store.hapticsOn)
                    optionToggleRow(icon: "📺", title: "SCREEN SHAKE", isOn: $store.screenShakeOn)
                    Divider().background(Color.white.opacity(0.14))
                    // Reset
                    Button {
                        TapFeedback.play()
                        showResetConfirm = true
                    } label: {
                        HStack(spacing: 12) {
                            Text("🗑")
                                .frame(width: 26)
                            Text("RESET PROGRESS")
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .foregroundColor(Color(red: 1.0, green: 0.55, blue: 0.48))
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
                .menuCard()
                .frame(width: 560)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
        }
        .onChange(of: store.musicOn) { _, _ in store.saveSettings() }
        .onChange(of: store.musicVolume) { _, _ in store.saveSettings() }
        .onChange(of: store.sfxOn) { _, _ in store.saveSettings() }
        .onChange(of: store.sfxVolume) { _, _ in store.saveSettings() }
        .onChange(of: store.hapticsOn) { _, _ in store.saveSettings() }
        .onChange(of: store.screenShakeOn) { _, _ in store.saveSettings() }
        .onChange(of: store.graphicsLow) { _, _ in store.saveSettings() }
        .confirmationDialog("Reset progress?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Reset", role: .destructive) {
                TapFeedback.play()
                store.resetProgress()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Stage unlocks and your best wave will be cleared. Your name, hero colors and friends stay.")
        }
    }

    private func optionToggleRow(icon: String, title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Text(icon)
                .frame(width: 26)
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(Color(red: 0.44, green: 0.28, blue: 0.80))
        }
    }

    private func volumeRow(value: Binding<Double>, enabled: Bool) -> some View {
        HStack(spacing: 12) {
            Text("Volume")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.66, green: 0.72, blue: 0.92))
                .padding(.leading, 38)
            Slider(value: value, in: 0...1)
                .tint(Color(red: 0.62, green: 0.48, blue: 0.98))
                .disabled(!enabled)
                .opacity(enabled ? 1 : 0.35)
            Text("\(Int((value.wrappedValue * 100).rounded()))%")
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .frame(width: 44, alignment: .trailing)
        }
    }
}

// MARK: - How to Play

private struct HowToPlayView: View {
    @ObservedObject var store: GameStore

    var body: some View {
        ZStack {
            SpookyBackdrop()

            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(store: store, title: "HOW TO PLAY")
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        missionCard
                        weaponsCard
                        legendCard
                    }
                    .padding(.bottom, 6)
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
        }
    }

    private var missionCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("THE MISSION")
            helpRow("👆", "Drag & hold anywhere — your hero aims and fires his rifle at your finger.")
            helpRow("🤝", "Teammates auto-fire at the nearest spider. Bigger team, more firepower.")
            helpRow("🚂", "Protect the train — bites and venom splashes cost HP. At zero HP, the run is over.")
            helpRow("💎", "Spiders drop green gems. Collect them and spend them between waves.")
            helpRow("⬆️", "Station upgrades: Rifle Damage, Fire Rate and Train Armor (+repair).")
            helpRow("⛽", "After Wave 2 you stop at a STATION — step through its cyan portal and your train becomes the ARMOURED form, with a TURRET mounted on the flatbed.")
            helpRow("💚", "Some trackside rocks carry a cluster of green gems — shoot it off (your teammates help) for bonus gems.")
            helpRow("🧰", "Golden crates drop from dead spiders (tanks always drop one) — grab the new weapon inside!")
            helpRow("☠️", "Every 5th wave, the spider-train boss chases you from behind. Kill it to clear the stage.")
            helpRow("🕷️", "When the boss is weakened, it LEAPS ON TOP of your wagon and tears at it — pour fire into it to knock it off!")
            helpRow("🏆", "Clear all 3 stages to win — then keep riding in Endless Mode.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .menuCard()
    }

    private var weaponsCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("WEAPONS YOU CAN FIND")
            helpRow("🔫", "RIFLE — your trusty starter. Steady damage, steady pace.")
            helpRow("💥", "SCATTERGUN — five pellets in a wide fan. Slow, but shreds up close.")
            helpRow("⚡", "RAPID FIRE — a bullet hose. Half damage per shot, more than double the speed.")
            helpRow("🧨", "HAND CANNON — huge glowing shells that blast spiders back. Very slow, very heavy.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .menuCard()
    }

    private var legendCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("KNOW YOUR SPIDERS")
            legendRow(color: Color(red: 0.85, green: 0.16, blue: 0.14), size: 38,
                      name: "CRAWLER", trait: "The basic biter — a round bright-red body. Marches in and chews the train.")
            legendRow(color: Color(red: 0.92, green: 0.32, blue: 0.26), size: 30,
                      name: "SPEEDER", trait: "A smaller red spider on thin legs. Very fast, and weaves side to side.")
            legendRow(color: Color(red: 0.90, green: 0.45, blue: 0.25), size: 38,
                      name: "WEBBER", trait: "Red with an orange tint. Drops in from the sky on a web thread.")
            legendRow(color: Color(red: 0.62, green: 0.75, blue: 0.35), size: 40,
                      name: "SPITTER", trait: "Red with a sickly green tint. Stops at range and lobs venom — shoot the blobs down!")
            legendRow(color: Color(red: 0.45, green: 0.20, blue: 0.22), size: 48,
                      name: "TANK", trait: "A giant dark-tinted red spider. Slow, huge HP, and bites three times as hard.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .menuCard()
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundColor(Color(red: 1.0, green: 0.91, blue: 0.66))
    }

    private func helpRow(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text(icon)
                .font(.system(size: 16))
                .frame(width: 26)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.90, green: 0.92, blue: 1.0))
        }
    }

    private func legendRow(color: Color, size: CGFloat, name: String, trait: String) -> some View {
        HStack(alignment: .center, spacing: 13) {
            SpiderGlyph(color: color, size: size)
                .frame(width: 50, height: 50)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(trait)
                    .font(.system(size: 12.5, weight: .regular, design: .rounded))
                    .foregroundColor(Color(red: 0.72, green: 0.78, blue: 0.95))
            }
        }
    }
}

// MARK: - Decorative helpers

/// The fuzzy hero, drawn with SwiftUI shapes for the menu preview.
private struct HeroPreview: View {
    let color: HeroColor

    var body: some View {
        ZStack {
            // Body
            Ellipse()
                .fill(color.swiftUIColor)
                .frame(width: 118, height: 132)
                .shadow(color: .black.opacity(0.35), radius: 8, y: 5)
            // Face oval
            Ellipse()
                .fill(Color(red: 1.0, green: 0.94, blue: 0.85))
                .frame(width: 76, height: 56)
                .offset(y: -16)
            // Cheeks
            Ellipse()
                .fill(Color(red: 0.95, green: 0.63, blue: 0.56).opacity(0.55))
                .frame(width: 16, height: 9)
                .offset(x: -26, y: 0)
            Ellipse()
                .fill(Color(red: 0.95, green: 0.63, blue: 0.56).opacity(0.55))
                .frame(width: 16, height: 9)
                .offset(x: 26, y: 0)
            // Eyes (happy dots)
            Ellipse()
                .fill(Color(red: 0.20, green: 0.15, blue: 0.12))
                .frame(width: 9, height: 11)
                .offset(x: -15, y: -20)
            Ellipse()
                .fill(Color(red: 0.20, green: 0.15, blue: 0.12))
                .frame(width: 9, height: 11)
                .offset(x: 15, y: -20)
            // Smile
            Path { path in
                path.addArc(center: CGPoint(x: 75, y: 66), radius: 9,
                            startAngle: .degrees(25), endAngle: .degrees(155),
                            clockwise: false)
            }
            .stroke(Color(red: 0.48, green: 0.23, blue: 0.18),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 150, height: 150)
        }
        .frame(width: 150, height: 150)
    }
}

/// A fixed, deterministic scatter of small stars.
private struct StarField: View {
    private let stars: [(x: CGFloat, y: CGFloat, r: CGFloat, o: Double)] = [
        (0.06, 0.12, 2.2, 0.9), (0.14, 0.30, 1.4, 0.5), (0.22, 0.08, 1.8, 0.7),
        (0.31, 0.22, 1.2, 0.45), (0.40, 0.10, 2.0, 0.8), (0.48, 0.28, 1.3, 0.5),
        (0.55, 0.06, 1.6, 0.65), (0.63, 0.18, 1.1, 0.4), (0.70, 0.32, 1.7, 0.6),
        (0.78, 0.10, 1.3, 0.5), (0.85, 0.24, 2.1, 0.85), (0.92, 0.14, 1.5, 0.55),
        (0.10, 0.55, 1.2, 0.35), (0.88, 0.52, 1.2, 0.35), (0.35, 0.42, 1.0, 0.3),
        (0.66, 0.44, 1.0, 0.3)
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(stars.enumerated()), id: \.offset) { _, star in
                    Circle()
                        .fill(Color.white.opacity(star.o))
                        .frame(width: star.r * 2, height: star.r * 2)
                        .position(x: star.x * geo.size.width, y: star.y * geo.size.height)
                }
            }
        }
    }
}
