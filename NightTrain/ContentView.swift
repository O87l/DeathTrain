import SwiftUI
import SpriteKit

/// Shared state between the SwiftUI shell (menu) and the SpriteKit game.
final class GameStore: ObservableObject {
    enum Screen { case menu, playing }
    @Published var screen: Screen = .menu
    @Published var selectedColor: HeroColor = .dustyBlue
    /// Incremented for every new run so SpriteView builds a fresh scene.
    @Published var session: Int = 0

    func startGame() {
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
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-demoAutoplay") { store.startGame() } }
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
        gameScene.playerColor = store.selectedColor
        gameScene.demoMode = ProcessInfo.processInfo.arguments.contains("-demoAutoplay")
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

// MARK: - Start screen

private struct MenuView: View {
    @ObservedObject var store: GameStore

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

            VStack(spacing: 14) {
                Text("DEATH TRAIN")
                    .font(.system(size: 54, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 0.92, green: 0.95, blue: 1.0))
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
                Text("Ride the night train. Blast the spiders. Protect the engine.")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(Color(red: 0.62, green: 0.71, blue: 0.85))

                HeroPreview(color: store.selectedColor)
                    .padding(.top, 2)

                Text("Choose your hero's color")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 0.75, green: 0.82, blue: 0.95))

                HStack(spacing: 14) {
                    ForEach(HeroColor.allCases, id: \.rawValue) { color in
                        Button {
                            store.selectedColor = color
                        } label: {
                            Circle()
                                .fill(color.swiftUIColor)
                                .frame(width: 44, height: 44)
                                .overlay(
                                    Circle().stroke(
                                        store.selectedColor == color ? Color.white : Color.white.opacity(0.25),
                                        lineWidth: store.selectedColor == color ? 3.5 : 1.5)
                                )
                                .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                                .scaleEffect(store.selectedColor == color ? 1.12 : 1.0)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text(store.selectedColor.displayName)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(Color(red: 0.62, green: 0.71, blue: 0.85))
                    .frame(height: 18)

                Button {
                    store.startGame()
                } label: {
                    Text("▶  PLAY")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 250, height: 58)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color(red: 0.16, green: 0.45, blue: 0.32))
                                .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)

                Text("Drag on the screen to aim — your hero fires. Survive the waves, spend gems on upgrades, and beware Wave 5…")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(Color(red: 0.55, green: 0.64, blue: 0.80))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }
            .padding(.horizontal, 24)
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
