import SwiftUI
import SpriteKit

/// Shared state between the SwiftUI shell (menu) and the SpriteKit game.
/// Team colors, player name and stage progress persist in UserDefaults.
final class GameStore: ObservableObject {
    enum Screen { case menu, playing }
    @Published var screen: Screen = .menu
    /// Fur color per hero slot; slot 0 is the player. Count = team size (1–4).
    @Published var teamColors: [HeroColor] = [.dustyBlue, .dustyPink, .sageGreen, .lavender]
    @Published var playerName: String = ""
    @Published var selectedStage: GameStage = .pineForest
    @Published var unlockedStage: GameStage = .pineForest
    /// Incremented for every new run so SpriteView builds a fresh scene.
    @Published var session: Int = 0

    private enum Keys {
        static let teamColors = "deathTrain.teamColors"
        static let playerName = "deathTrain.playerName"
        static let unlockedStage = "deathTrain.unlockedStage"
        static let selectedStage = "deathTrain.selectedStage"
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
    }

    func setTeamSize(_ size: Int) {
        let clamped = min(4, max(1, size))
        while teamColors.count < clamped {
            let next = HeroColor.allCases.first { !teamColors.contains($0) } ?? .dustyBlue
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
        if nextRaw <= GameStage.hauntedHollow.rawValue, nextRaw > unlockedStage.rawValue {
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

    func startGame() {
        saveProfile()
        session += 1
        screen = .playing
    }

    func exitToMenu() {
        screen = .menu
    }
}

struct ContentView: View {
    @StateObject private var store = GameStore()

    var body: some View {
        ZStack {
            switch store.screen {
            case .menu:
                MenuView(store: store)
            case .playing:
                GameView(store: store)
            }
        }
        .background(Color(red: 0.04, green: 0.06, blue: 0.15))
        .statusBarHidden(true)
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
        gameScene.onStageCleared = { cleared in
            DispatchQueue.main.async { store.unlockStage(after: cleared) }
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

// MARK: - Start screen (lobby)

private struct MenuView: View {
    @ObservedObject var store: GameStore
    @State private var selectedSlot: Int = 0

    private static let teamNames = ["", "SOLO", "DUO", "TRIO", "SQUAD"]

    var body: some View {
        ZStack {
            // Night sky gradient
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.06, blue: 0.15),
                         Color(red: 0.09, green: 0.15, blue: 0.30),
                         Color(red: 0.17, green: 0.29, blue: 0.45)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            // Moon + glow (top right)
            Circle()
                .fill(Color(red: 0.96, green: 0.94, blue: 0.85))
                .frame(width: 74, height: 74)
                .shadow(color: Color(red: 0.91, green: 0.89, blue: 0.78).opacity(0.8), radius: 34)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, 36)
                .padding(.trailing, 64)

            // Stars
            StarField()
                .ignoresSafeArea()

            HStack(alignment: .top, spacing: 30) {
                leftColumn
                rightColumn
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 14)
        }
        .onChange(of: store.teamColors.count) { _, newCount in
            if selectedSlot >= newCount { selectedSlot = 0 }
        }
    }

    // Title, name, stage select, play
    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("DEATH TRAIN")
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundColor(Color(red: 0.92, green: 0.95, blue: 1.0))
                .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
            Text("Ride the night train. Blast the spiders. Protect the engine.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.62, green: 0.71, blue: 0.85))

            Text("YOUR NAME")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.75, green: 0.82, blue: 0.95))
                .padding(.top, 4)
            TextField("Enter your name", text: $store.playerName)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 12)
                .frame(width: 252, height: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.25), lineWidth: 1))
                .onChange(of: store.playerName) { _, newValue in
                    if newValue.count > 14 {
                        store.playerName = String(newValue.prefix(14))
                    }
                    store.saveProfile()
                }

            Text("STAGE")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.75, green: 0.82, blue: 0.95))
                .padding(.top, 4)
            VStack(spacing: 7) {
                ForEach(GameStage.allCases, id: \.rawValue) { stage in
                    stageButton(stage)
                }
            }

            Button {
                store.startGame()
            } label: {
                Text("▶  PLAY")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .frame(width: 252, height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 15)
                            .fill(Color(red: 0.16, green: 0.45, blue: 0.32))
                            .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 6)

            Text("Drag on the screen to aim — your hero fires. Spend gems on upgrades between waves, and beware the Death Spider on Wave 5…")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundColor(Color(red: 0.55, green: 0.64, blue: 0.80))
                .frame(maxWidth: 252, alignment: .leading)
        }
    }

    private func stageButton(_ stage: GameStage) -> some View {
        let locked = stage.rawValue > store.unlockedStage.rawValue
        let selected = store.selectedStage == stage
        return Button {
            store.selectStage(stage)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(locked ? "🔒 \(stage.displayName)" : stage.displayName)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(locked ? "Clear the previous stage" : stage.subtitle)
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(Color(red: 0.62, green: 0.71, blue: 0.85))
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
                    .fill(selected ? Color.white.opacity(0.16) : Color.white.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(selected ? Color.white.opacity(0.5) : Color.white.opacity(0.15), lineWidth: 1)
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
                .foregroundColor(Color(red: 0.75, green: 0.82, blue: 0.95))
            HStack(spacing: 8) {
                ForEach(1...4, id: \.self) { n in
                    Button {
                        store.setTeamSize(n)
                    } label: {
                        Text(MenuView.teamNames[n])
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(width: 70, height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: 9)
                                    .fill(store.teamColors.count == n
                                          ? Color(red: 0.16, green: 0.45, blue: 0.32)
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
                .foregroundColor(Color(red: 0.75, green: 0.82, blue: 0.95))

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
                .foregroundColor(Color(red: 0.62, green: 0.71, blue: 0.85))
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
                                     : Color(red: 0.62, green: 0.71, blue: 0.85))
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
                    .fill(isSelected ? Color.white.opacity(0.13) : Color.white.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.white.opacity(0.6) : Color.white.opacity(0.12),
                            lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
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
