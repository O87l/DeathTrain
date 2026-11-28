import SpriteKit
import UIKit

/// All artwork in Death Train is procedural: every texture is drawn once with
/// CoreGraphics and then reused by many nodes (performance + no asset files).
enum TextureFactory {

    private static var cache: [String: SKTexture] = [:]

    private static func cached(_ key: String, _ make: () -> SKTexture) -> SKTexture {
        if let tex = cache[key] { return tex }
        let tex = make()
        cache[key] = tex
        return tex
    }

    /// Renders a drawing closure into a texture. `size` is in points.
    private static func makeTexture(size: CGSize, scale: CGFloat = 2.0,
                                    draw: (CGContext, CGSize) -> Void) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            draw(context.cgContext, size)
        }
        return SKTexture(image: image)
    }

    private static func linearGradient(_ ctx: CGContext, colors: [UIColor],
                                       locations: [CGFloat], from: CGPoint, to: CGPoint) {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let grad = CGGradient(colorsSpace: space,
                                    colors: colors.map { $0.cgColor } as CFArray,
                                    locations: locations) else { return }
        ctx.drawLinearGradient(grad, start: from, end: to, options: [])
    }

    private static func radialGradient(_ ctx: CGContext, colors: [UIColor],
                                       locations: [CGFloat], center: CGPoint, radius: CGFloat) {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let grad = CGGradient(colorsSpace: space,
                                    colors: colors.map { $0.cgColor } as CFArray,
                                    locations: locations) else { return }
        ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0,
                               endCenter: center, endRadius: radius, options: [])
    }

    // MARK: - Glow / particle basics

    /// Soft radial glow (lantern light, muzzle flash, moon halo). Tint via the color argument.
    static func radialGlow(color: UIColor, key: String, size: CGFloat = 180) -> SKTexture {
        cached("glow-\(key)") {
            makeTexture(size: CGSize(width: size, height: size)) { ctx, sz in
                radialGradient(ctx,
                               colors: [color.withAlphaComponent(0.85),
                                        color.withAlphaComponent(0.35),
                                        color.withAlphaComponent(0)],
                               locations: [0, 0.35, 1],
                               center: CGPoint(x: sz.width / 2, y: sz.height / 2),
                               radius: sz.width / 2)
            }
        }
    }

    /// Soft white circle used by particle emitters (steam, smoke, sparks when tinted).
    static func softCircle() -> SKTexture {
        cached("softCircle") {
            makeTexture(size: CGSize(width: 64, height: 64)) { ctx, sz in
                radialGradient(ctx,
                               colors: [UIColor.white.withAlphaComponent(1),
                                        UIColor.white.withAlphaComponent(0.4),
                                        UIColor.white.withAlphaComponent(0)],
                               locations: [0, 0.55, 1],
                               center: CGPoint(x: 32, y: 32), radius: 32)
            }
        }
    }

    /// Four-point sparkle star (gem sparkles, hit flashes).
    static func spark() -> SKTexture {
        cached("spark") {
            makeTexture(size: CGSize(width: 48, height: 48)) { ctx, _ in
                let c = CGPoint(x: 24, y: 24)
                let path = CGMutablePath()
                let spikes: [(CGFloat, CGFloat)] = [(24, 1), (28, 20), (47, 24), (28, 28),
                                                    (24, 47), (20, 28), (1, 24), (20, 20)]
                path.move(to: CGPoint(x: spikes[0].0, y: spikes[0].1))
                for s in spikes.dropFirst() { path.addLine(to: CGPoint(x: s.0, y: s.1)) }
                path.closeSubpath()
                ctx.addPath(path)
                ctx.setFillColor(UIColor(hex: 0xFFF3B0).cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8))
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillPath()
            }
        }
    }

    /// Bullet tracer: a bright capsule with a hot core.
    static func tracer() -> SKTexture {
        cached("tracer") {
            makeTexture(size: CGSize(width: 40, height: 10)) { ctx, _ in
                let outer = UIBezierPath(roundedRect: CGRect(x: 1, y: 2, width: 38, height: 6),
                                         cornerRadius: 3)
                ctx.addPath(outer.cgPath)
                ctx.setFillColor(UIColor(hex: 0xFFDF6B).cgColor)
                ctx.fillPath()
                let inner = UIBezierPath(roundedRect: CGRect(x: 8, y: 3.5, width: 26, height: 3),
                                         cornerRadius: 1.5)
                ctx.addPath(inner.cgPath)
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillPath()
            }
        }
    }

    // MARK: - Environment

    /// Vertical night-sky gradient with a faint band above the horizon.
    /// Colors come from the active stage theme; `key` keeps per-stage textures cached apart.
    static func sky(size: CGSize, top: UIColor, mid: UIColor, band: UIColor,
                    horizon: UIColor, key: String) -> SKTexture {
        cached("sky-\(key)") {
            makeTexture(size: size) { ctx, sz in
                // Note: image space is y-down; scene flips textures so the first
                // color lands at the TOP of the sprite.
                linearGradient(ctx,
                               colors: [top, mid, band, horizon],
                               locations: [0, 0.45, 0.78, 1],
                               from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: sz.height))
            }
        }
    }

    /// Transparent starfield tile with soft random stars.
    static func starfield(size: CGSize, count: Int = 90) -> SKTexture {
        cached("starfield") {
            makeTexture(size: size) { ctx, sz in
                var seed: UInt64 = 0x9E3779B97F4A7C15
                func rand(_ upper: CGFloat) -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return CGFloat((seed >> 33) % 10000) / 10000.0 * upper
                }
                for _ in 0..<count {
                    let x = rand(sz.width), y = rand(sz.height)
                    let r = 0.7 + rand(1.6)
                    let a = 0.25 + rand(0.75)
                    ctx.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                    ctx.setFillColor(UIColor.white.withAlphaComponent(a).cgColor)
                    ctx.fillPath()
                }
            }
        }
    }

    /// Pale moon disc with subtle craters (glow is a separate sprite).
    static func moon() -> SKTexture {
        cached("moon") {
            makeTexture(size: CGSize(width: 120, height: 120)) { ctx, _ in
                ctx.addEllipse(in: CGRect(x: 6, y: 6, width: 108, height: 108))
                ctx.setFillColor(UIColor(hex: 0xF5EFD8).cgColor)
                ctx.fillPath()
                ctx.setFillColor(UIColor(hex: 0xCFC7A8).withAlphaComponent(0.35).cgColor)
                for (x, y, r) in [(38, 40, 11), (74, 66, 8), (56, 84, 6), (82, 30, 5)] as [(CGFloat, CGFloat, CGFloat)] {
                    ctx.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                    ctx.fillPath()
                }
            }
        }
    }

    /// Pine tree silhouette.
    static func pine(color: UIColor, key: String) -> SKTexture {
        cached("pine-\(key)") {
            makeTexture(size: CGSize(width: 120, height: 220)) { ctx, _ in
                ctx.setFillColor(color.cgColor)
                // Trunk
                ctx.fill(CGRect(x: 54, y: 188, width: 12, height: 30))
                // Three layered branches (image space: y grows downward, tree top at y=0)
                let tiers: [(CGFloat, CGFloat, CGFloat)] = [(6, 84, 64), (58, 118, 92), (112, 152, 116)]
                for (top, bottom, halfWidth) in tiers {
                    let path = CGMutablePath()
                    path.move(to: CGPoint(x: 60, y: top))
                    path.addLine(to: CGPoint(x: 60 + halfWidth, y: bottom))
                    path.addLine(to: CGPoint(x: 60 - halfWidth, y: bottom))
                    path.closeSubpath()
                    ctx.addPath(path)
                    ctx.fillPath()
                }
            }
        }
    }

    /// Rocky mountain silhouette with jagged peaks (stage 2 scenery).
    static func mountain(color: UIColor, key: String) -> SKTexture {
        cached("mountain-\(key)") {
            makeTexture(size: CGSize(width: 220, height: 200)) { ctx, _ in
                ctx.setFillColor(color.cgColor)
                // Jagged ridge line across the canvas (image space: y grows downward)
                let ridge: [(CGFloat, CGFloat)] = [
                    (0, 150), (26, 96), (48, 122), (78, 52), (104, 96),
                    (128, 34), (156, 88), (182, 62), (204, 110), (220, 92)
                ]
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0, y: 200))
                for (x, y) in ridge { path.addLine(to: CGPoint(x: x, y: y)) }
                path.addLine(to: CGPoint(x: 220, y: 200))
                path.closeSubpath()
                ctx.addPath(path)
                ctx.fillPath()
                // Pale ridge highlight on the two highest peaks
                ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.13).cgColor)
                ctx.setLineWidth(3)
                ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: 70, y: 62)); ctx.addLine(to: CGPoint(x: 78, y: 52)); ctx.addLine(to: CGPoint(x: 88, y: 66))
                ctx.move(to: CGPoint(x: 119, y: 46)); ctx.addLine(to: CGPoint(x: 128, y: 34)); ctx.addLine(to: CGPoint(x: 138, y: 50))
                ctx.strokePath()
            }
        }
    }

    /// Dead twisted tree silhouette with bare branches (stage 3 scenery).
    static func deadTree(color: UIColor, key: String) -> SKTexture {
        cached("deadTree-\(key)") {
            makeTexture(size: CGSize(width: 120, height: 220)) { ctx, _ in
                ctx.setFillColor(color.cgColor)
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineCap(.round)
                // Twisted tapered trunk (filled path, leaning as it rises)
                let trunk = CGMutablePath()
                trunk.move(to: CGPoint(x: 48, y: 220))
                trunk.addQuadCurve(to: CGPoint(x: 58, y: 120), control: CGPoint(x: 46, y: 168))
                trunk.addQuadCurve(to: CGPoint(x: 66, y: 58), control: CGPoint(x: 62, y: 88))
                trunk.addQuadCurve(to: CGPoint(x: 74, y: 120), control: CGPoint(x: 76, y: 92))
                trunk.addQuadCurve(to: CGPoint(x: 76, y: 220), control: CGPoint(x: 74, y: 170))
                trunk.closeSubpath()
                ctx.addPath(trunk)
                ctx.fillPath()
                // Bare branches reaching up and out
                let branches: [(CGPoint, CGPoint, CGPoint, CGFloat)] = [
                    (CGPoint(x: 64, y: 96), CGPoint(x: 34, y: 66), CGPoint(x: 16, y: 30), 6),
                    (CGPoint(x: 66, y: 78), CGPoint(x: 88, y: 52), CGPoint(x: 104, y: 22), 5),
                    (CGPoint(x: 62, y: 118), CGPoint(x: 36, y: 100), CGPoint(x: 20, y: 76), 4.5),
                    (CGPoint(x: 68, y: 104), CGPoint(x: 92, y: 88), CGPoint(x: 106, y: 60), 4)
                ]
                for (from, control, to, width) in branches {
                    ctx.setLineWidth(width)
                    ctx.move(to: from)
                    ctx.addQuadCurve(to: to, control: control)
                    ctx.strokePath()
                    // Small twig at each branch tip
                    ctx.setLineWidth(2.2)
                    ctx.move(to: to)
                    ctx.addLine(to: CGPoint(x: to.x + (to.x < 60 ? -7 : 7), y: to.y - 12))
                    ctx.strokePath()
                }
                // Roots
                ctx.setLineWidth(5)
                ctx.move(to: CGPoint(x: 54, y: 214)); ctx.addLine(to: CGPoint(x: 34, y: 220))
                ctx.move(to: CGPoint(x: 70, y: 214)); ctx.addLine(to: CGPoint(x: 90, y: 220))
                ctx.strokePath()
            }
        }
    }

    /// Tileable ground strip (256 wide): ballast, two steel rails, wooden sleepers.
    /// The top of the texture is the rail level. Ballast colors come from the stage theme.
    static func groundStrip(key: String, top: UIColor, mid: UIColor, bottom: UIColor) -> SKTexture {
        cached("groundStrip-\(key)") {
            makeTexture(size: CGSize(width: 256, height: 176)) { ctx, sz in
                linearGradient(ctx,
                               colors: [top, mid, bottom],
                               locations: [0, 0.25, 1],
                               from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: sz.height))
                // Sleepers (tileable: centers at 32/96/160/224)
                ctx.setFillColor(Palette.woodDark.cgColor)
                for cx in [32, 96, 160, 224] as [CGFloat] {
                    ctx.fill(CGRect(x: cx - 17, y: 2, width: 34, height: 34))
                }
                ctx.setFillColor(Palette.woodMid.withAlphaComponent(0.7).cgColor)
                for cx in [32, 96, 160, 224] as [CGFloat] {
                    ctx.fill(CGRect(x: cx - 17, y: 2, width: 34, height: 5))
                }
                // Two steel rails with a bright top edge
                for railY in [10, 26] as [CGFloat] {
                    ctx.setFillColor(UIColor(hex: 0x79868F).cgColor)
                    ctx.fill(CGRect(x: 0, y: railY, width: sz.width, height: 5))
                    ctx.setFillColor(UIColor.white.withAlphaComponent(0.4).cgColor)
                    ctx.fill(CGRect(x: 0, y: railY, width: sz.width, height: 1.5))
                }
            }
        }
    }

    /// Locomotive / wagon wheel with spokes and a brass hub.
    static func wheel() -> SKTexture {
        cached("wheel") {
            makeTexture(size: CGSize(width: 96, height: 96)) { ctx, _ in
                let c = CGPoint(x: 48, y: 48)
                ctx.addEllipse(in: CGRect(x: 3, y: 3, width: 90, height: 90))
                ctx.setFillColor(Palette.ironDark.cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 3, y: 3, width: 90, height: 90))
                ctx.setStrokeColor(Palette.ironLight.cgColor)
                ctx.setLineWidth(4)
                ctx.strokePath()
                // Spokes
                ctx.setStrokeColor(UIColor(hex: 0x5A4632).cgColor)
                ctx.setLineWidth(7)
                for i in 0..<6 {
                    let a = CGFloat(i) * .pi / 3
                    ctx.move(to: c)
                    ctx.addLine(to: CGPoint(x: c.x + cos(a) * 40, y: c.y + sin(a) * 40))
                    ctx.strokePath()
                }
                // Hub
                ctx.addEllipse(in: CGRect(x: 34, y: 34, width: 28, height: 28))
                ctx.setFillColor(Palette.brass.cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 42, y: 42, width: 12, height: 12))
                ctx.setFillColor(Palette.ironDark.cgColor)
                ctx.fillPath()
            }
        }
    }

    /// Collectible gem (teal diamond with facets + sparkle).
    static func gem() -> SKTexture {
        cached("gem") {
            makeTexture(size: CGSize(width: 44, height: 44)) { ctx, _ in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 22, y: 3))
                path.addLine(to: CGPoint(x: 39, y: 16))
                path.addLine(to: CGPoint(x: 22, y: 41))
                path.addLine(to: CGPoint(x: 5, y: 16))
                path.closeSubpath()
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                linearGradient(ctx, colors: [Palette.gemCore, Palette.gemDeep],
                               locations: [0, 1],
                               from: CGPoint(x: 22, y: 0), to: CGPoint(x: 22, y: 44))
                ctx.restoreGState()
                ctx.addPath(path)
                ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.75).cgColor)
                ctx.setLineWidth(1.6)
                ctx.strokePath()
                // Facet lines
                ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.45).cgColor)
                ctx.setLineWidth(1)
                ctx.move(to: CGPoint(x: 5, y: 16)); ctx.addLine(to: CGPoint(x: 39, y: 16))
                ctx.move(to: CGPoint(x: 22, y: 3)); ctx.addLine(to: CGPoint(x: 22, y: 41))
                ctx.strokePath()
            }
        }
    }

    // MARK: - Characters

    /// The fuzzy hero, drawn for one fur color. One soft hooded body, face = light
    /// oval window, happy closed eyes, open smile, rosy cheeks, little arms and feet.
    static func hero(fur: HeroColor) -> SKTexture {
        cached("hero-\(fur.rawValue)") {
            makeTexture(size: CGSize(width: 150, height: 170)) { ctx, _ in
                let furColor = fur.uiColor
                let dark = fur.darker
                // Feet
                ctx.setFillColor(dark.cgColor)
                ctx.addEllipse(in: CGRect(x: 34, y: 148, width: 34, height: 16))
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 82, y: 148, width: 34, height: 16))
                ctx.fillPath()
                // Arms (slightly darker ellipses at the sides, angled)
                for (cx, angle) in [(CGFloat(16), CGFloat(-0.35)), (CGFloat(134), CGFloat(0.35))] {
                    ctx.saveGState()
                    ctx.translateBy(x: cx, y: 104)
                    ctx.rotate(by: angle)
                    ctx.addEllipse(in: CGRect(x: -11, y: -26, width: 22, height: 52))
                    ctx.setFillColor(dark.cgColor)
                    ctx.fillPath()
                    ctx.restoreGState()
                }
                // Body blob with a gently scalloped (fuzzy) outline
                let center = CGPoint(x: 75, y: 88)
                let path = CGMutablePath()
                let points = 28
                var outline: [CGPoint] = []
                for i in 0..<points {
                    let t = CGFloat(i) / CGFloat(points) * .pi * 2
                    let wobble = 1 + 0.035 * sin(t * 9)
                    let rx = 57 * wobble, ry = 66 * wobble
                    outline.append(CGPoint(x: center.x + cos(t) * rx, y: center.y + sin(t) * ry))
                }
                path.move(to: outline[0])
                for i in 0..<points {
                    let p = outline[i]
                    let q = outline[(i + 1) % points]
                    let mid = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
                    path.addQuadCurve(to: mid, control: p)
                }
                path.closeSubpath()
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                linearGradient(ctx, colors: [fur.lighter, furColor, dark],
                               locations: [0, 0.45, 1],
                               from: CGPoint(x: 75, y: 18), to: CGPoint(x: 75, y: 158))
                ctx.restoreGState()
                ctx.addPath(path)
                ctx.setStrokeColor(dark.cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
                // Face oval (the window in the hood)
                let faceRect = CGRect(x: 33, y: 44, width: 84, height: 64)
                ctx.addEllipse(in: faceRect)
                ctx.setFillColor(Palette.faceCream.cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: faceRect)
                ctx.setStrokeColor(Palette.faceOutline.withAlphaComponent(0.6).cgColor)
                ctx.setLineWidth(2)
                ctx.strokePath()
                // Cheeks
                ctx.setFillColor(Palette.cheek.withAlphaComponent(0.55).cgColor)
                ctx.addEllipse(in: CGRect(x: 40, y: 84, width: 17, height: 10))
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 93, y: 84, width: 17, height: 10))
                ctx.fillPath()
                // Happy closed eyes (arcs)
                ctx.setStrokeColor(Palette.eyeDark.cgColor)
                ctx.setLineWidth(3.4)
                ctx.setLineCap(.round)
                for ex in [58, 92] as [CGFloat] {
                    let eye = UIBezierPath(arcCenter: CGPoint(x: ex, y: 76), radius: 6,
                                           startAngle: .pi, endAngle: 2 * .pi, clockwise: true)
                    ctx.addPath(eye.cgPath)
                    ctx.strokePath()
                }
                // Open smile with tongue
                ctx.addEllipse(in: CGRect(x: 67, y: 86, width: 16, height: 12))
                ctx.setFillColor(Palette.mouth.cgColor)
                ctx.fillPath()
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 67, y: 86, width: 16, height: 12))
                ctx.clip()
                ctx.addEllipse(in: CGRect(x: 69, y: 93, width: 12, height: 7))
                ctx.setFillColor(Palette.tongue.cgColor)
                ctx.fillPath()
                ctx.restoreGState()
            }
        }
    }

    /// Spider body for the basic crawler (legs are separate animated nodes).
    static func spiderBody() -> SKTexture { spiderBody(for: .crawler) }

    /// Spider body per enemy type — each type reads differently at a glance.
    /// The spider faces LEFT. Canvas is 110x86 for every type; the node scales it.
    static func spiderBody(for kind: SpiderNode.Kind) -> SKTexture {
        cached("spiderBody-\(kind)") {
            makeTexture(size: CGSize(width: 110, height: 86)) { ctx, _ in
                switch kind {
                case .crawler: drawCrawlerBody(ctx)
                case .speeder: drawSpeederBody(ctx)
                case .webber:  drawWebberBody(ctx)
                case .tank:    drawTankBody(ctx)
                case .spitter: drawSpitterBody(ctx)
                }
            }
        }
    }

    /// Shared eye cluster + fangs at the front (left) of a spider body.
    private static func drawSpiderFace(_ ctx: CGContext, eyeX: CGFloat, eyeY: CGFloat, scale: CGFloat = 1) {
        ctx.setFillColor(Palette.spiderEye.cgColor)
        ctx.addEllipse(in: CGRect(x: eyeX, y: eyeY, width: 7 * scale, height: 7 * scale))
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: eyeX, y: eyeY + 12 * scale, width: 7 * scale, height: 7 * scale))
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: eyeX + 9 * scale, y: eyeY + 5 * scale, width: 5 * scale, height: 5 * scale))
        ctx.fillPath()
        ctx.setFillColor(UIColor(hex: 0xE8E4DA).cgColor)
        let fang1 = CGMutablePath()
        fang1.move(to: CGPoint(x: eyeX - 2, y: eyeY + 4)); fang1.addLine(to: CGPoint(x: eyeX - 8, y: eyeY + 8)); fang1.addLine(to: CGPoint(x: eyeX - 2, y: eyeY + 10))
        fang1.closeSubpath()
        ctx.addPath(fang1); ctx.fillPath()
        let fang2 = CGMutablePath()
        fang2.move(to: CGPoint(x: eyeX - 2, y: eyeY + 14)); fang2.addLine(to: CGPoint(x: eyeX - 8, y: eyeY + 10)); fang2.addLine(to: CGPoint(x: eyeX - 2, y: eyeY + 8))
        fang2.closeSubpath()
        ctx.addPath(fang2); ctx.fillPath()
    }

    private static func drawCrawlerBody(_ ctx: CGContext) {
        // Abdomen (right / rear)
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: 8, y: 18, width: 62, height: 52))
        ctx.clip()
        radialGradient(ctx, colors: [UIColor(hex: 0x4A4258), Palette.spiderBody, Palette.spiderDark],
                       locations: [0, 0.55, 1], center: CGPoint(x: 34, y: 34), radius: 44)
        ctx.restoreGState()
        // Head / thorax (left / front)
        ctx.addEllipse(in: CGRect(x: 58, y: 24, width: 44, height: 40))
        ctx.setFillColor(Palette.spiderDark.cgColor)
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: 64, y: 28, width: 20, height: 12))
        ctx.setFillColor(UIColor.white.withAlphaComponent(0.10).cgColor)
        ctx.fillPath()
        drawSpiderFace(ctx, eyeX: 62, eyeY: 36)
    }

    private static func drawSpeederBody(_ ctx: CGContext) {
        // Slim, stretched abdomen — built for speed
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: 14, y: 27, width: 48, height: 34))
        ctx.clip()
        radialGradient(ctx, colors: [UIColor(hex: 0x5C526E), UIColor(hex: 0x3A3446), UIColor(hex: 0x2A2436)],
                       locations: [0, 0.55, 1], center: CGPoint(x: 34, y: 40), radius: 34)
        ctx.restoreGState()
        // Small thorax
        ctx.addEllipse(in: CGRect(x: 60, y: 29, width: 38, height: 30))
        ctx.setFillColor(UIColor(hex: 0x2A2436).cgColor)
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: 66, y: 32, width: 16, height: 9))
        ctx.setFillColor(UIColor.white.withAlphaComponent(0.12).cgColor)
        ctx.fillPath()
        drawSpiderFace(ctx, eyeX: 63, eyeY: 38, scale: 0.85)
    }

    private static func drawWebberBody(_ ctx: CGContext) {
        // Rounder abdomen with a pale spiral marking — the web weaver
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: 10, y: 13, width: 58, height: 58))
        ctx.clip()
        radialGradient(ctx, colors: [UIColor(hex: 0x584A66), UIColor(hex: 0x3E3450), Palette.spiderDark],
                       locations: [0, 0.55, 1], center: CGPoint(x: 36, y: 36), radius: 42)
        ctx.restoreGState()
        // Pale spiral marking on the abdomen
        ctx.setStrokeColor(UIColor(hex: 0xE8DFC8).withAlphaComponent(0.55).cgColor)
        ctx.setLineCap(.round)
        for (inset, width) in [(CGFloat(14), CGFloat(2.6)), (CGFloat(20), CGFloat(2.2)), (CGFloat(25), CGFloat(1.8))] {
            ctx.setLineWidth(width)
            ctx.addEllipse(in: CGRect(x: 10 + inset, y: 13 + inset, width: 58 - inset * 2, height: 58 - inset * 2))
            ctx.strokePath()
        }
        ctx.setFillColor(UIColor(hex: 0xE8DFC8).withAlphaComponent(0.7).cgColor)
        ctx.addEllipse(in: CGRect(x: 36, y: 39, width: 6, height: 6))
        ctx.fillPath()
        // Thorax
        ctx.addEllipse(in: CGRect(x: 58, y: 24, width: 44, height: 40))
        ctx.setFillColor(Palette.spiderDark.cgColor)
        ctx.fillPath()
        drawSpiderFace(ctx, eyeX: 62, eyeY: 36)
    }

    private static func drawTankBody(_ ctx: CGContext) {
        // Heavy dark abdomen under overlapping iron armor plates
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: 6, y: 14, width: 66, height: 58))
        ctx.clip()
        radialGradient(ctx, colors: [UIColor(hex: 0x352D42), UIColor(hex: 0x241F2E), UIColor(hex: 0x17131F)],
                       locations: [0, 0.55, 1], center: CGPoint(x: 36, y: 36), radius: 46)
        ctx.restoreGState()
        // Armor plates arcing over the back (clipped to the abdomen silhouette)
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: 6, y: 14, width: 66, height: 58))
        ctx.clip()
        for (i, px) in [14, 30, 46].enumerated() {
            let plate = CGRect(x: CGFloat(px), y: 8, width: 20, height: 40)
            ctx.addEllipse(in: plate)
            ctx.setFillColor((i % 2 == 0 ? Palette.ironMid : Palette.ironDark).cgColor)
            ctx.fillPath()
            ctx.addEllipse(in: plate)
            ctx.setStrokeColor(Palette.ironLight.cgColor)
            ctx.setLineWidth(1.6)
            ctx.strokePath()
        }
        ctx.restoreGState()
        // Brass rivets along the front plate
        ctx.setFillColor(Palette.brass.cgColor)
        for ry in [22, 34, 46] as [CGFloat] {
            ctx.addEllipse(in: CGRect(x: 62, y: ry, width: 4.5, height: 4.5))
            ctx.fillPath()
        }
        // Thorax with an iron cap
        ctx.addEllipse(in: CGRect(x: 58, y: 22, width: 46, height: 44))
        ctx.setFillColor(UIColor(hex: 0x17131F).cgColor)
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: 62, y: 20, width: 38, height: 20))
        ctx.setFillColor(Palette.ironMid.cgColor)
        ctx.fillPath()
        drawSpiderFace(ctx, eyeX: 62, eyeY: 36)
    }

    private static func drawSpitterBody(_ ctx: CGContext) {
        // Swollen venom sac abdomen in sickly greens with purple veins
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: 4, y: 10, width: 66, height: 62))
        ctx.clip()
        radialGradient(ctx, colors: [UIColor(hex: 0x7A8A4E), UIColor(hex: 0x4E5C33), UIColor(hex: 0x37402A)],
                       locations: [0, 0.55, 1], center: CGPoint(x: 32, y: 34), radius: 46)
        ctx.restoreGState()
        // Sac highlight + veins
        ctx.addEllipse(in: CGRect(x: 16, y: 18, width: 24, height: 15))
        ctx.setFillColor(UIColor.white.withAlphaComponent(0.20).cgColor)
        ctx.fillPath()
        ctx.setFillColor(UIColor(hex: 0x7A5C8F).withAlphaComponent(0.5).cgColor)
        for (x, y, r) in [(24, 48, 4), (42, 56, 3), (52, 40, 3), (30, 62, 2.5)] as [(CGFloat, CGFloat, CGFloat)] {
            ctx.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            ctx.fillPath()
        }
        // Thorax
        ctx.addEllipse(in: CGRect(x: 58, y: 24, width: 44, height: 40))
        ctx.setFillColor(UIColor(hex: 0x2E3623).cgColor)
        ctx.fillPath()
        drawSpiderFace(ctx, eyeX: 62, eyeY: 36)
    }

    /// Venom blob lobbed by the spitter: a glowing green droplet.
    static func venom() -> SKTexture {
        cached("venom") {
            makeTexture(size: CGSize(width: 30, height: 30)) { ctx, _ in
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 1, y: 1, width: 28, height: 28))
                ctx.clip()
                radialGradient(ctx, colors: [UIColor(hex: 0xD8F79A), UIColor(hex: 0x9BE15D), UIColor(hex: 0x5C8A2E)],
                               locations: [0, 0.45, 1], center: CGPoint(x: 13, y: 12), radius: 15)
                ctx.restoreGState()
                ctx.addEllipse(in: CGRect(x: 8, y: 6, width: 7, height: 5))
                ctx.setFillColor(UIColor.white.withAlphaComponent(0.65).cgColor)
                ctx.fillPath()
            }
        }
    }

    /// Giant spider-train boss body: huge dark spider fused with an iron boiler front.
    /// Faces LEFT. Legs / chimney steam / lantern are separate nodes in Boss.swift.
    static func bossBody() -> SKTexture {
        cached("bossBody") {
            makeTexture(size: CGSize(width: 440, height: 330)) { ctx, _ in
                // Giant abdomen (right / rear)
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 150, y: 55, width: 270, height: 220))
                ctx.clip()
                radialGradient(ctx, colors: [UIColor(hex: 0x554B66), Palette.spiderBody, Palette.spiderDark],
                               locations: [0, 0.5, 1], center: CGPoint(x: 250, y: 120), radius: 190)
                ctx.restoreGState()
                ctx.addEllipse(in: CGRect(x: 150, y: 55, width: 270, height: 220))
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.35).cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
                // Thorax
                ctx.addEllipse(in: CGRect(x: 92, y: 96, width: 130, height: 140))
                ctx.setFillColor(Palette.spiderDark.cgColor)
                ctx.fillPath()
                // Boiler fused to the front (left): iron cylinder with brass bands
                let boiler = CGRect(x: 18, y: 118, width: 150, height: 104)
                ctx.saveGState()
                let boilerPath = UIBezierPath(roundedRect: boiler, cornerRadius: 46)
                ctx.addPath(boilerPath.cgPath)
                ctx.clip()
                linearGradient(ctx, colors: [Palette.ironLight, Palette.ironMid, Palette.ironDark],
                               locations: [0, 0.5, 1],
                               from: CGPoint(x: 0, y: boiler.minY), to: CGPoint(x: 0, y: boiler.maxY))
                ctx.restoreGState()
                ctx.setFillColor(Palette.brass.cgColor)
                for bx in [52, 96, 138] as [CGFloat] {
                    ctx.fill(CGRect(x: bx, y: boiler.minY + 4, width: 9, height: boiler.height - 8))
                }
                // Boiler front plate + rivets
                ctx.addEllipse(in: CGRect(x: 2, y: 122, width: 44, height: 96))
                ctx.setFillColor(Palette.ironDark.cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 2, y: 122, width: 44, height: 96))
                ctx.setStrokeColor(Palette.brass.cgColor)
                ctx.setLineWidth(4)
                ctx.strokePath()
                ctx.setFillColor(Palette.brassLight.cgColor)
                for i in 0..<6 {
                    let a = CGFloat(i) / 6 * .pi * 2
                    ctx.addEllipse(in: CGRect(x: 24 + cos(a) * 15 - 2.5, y: 170 + sin(a) * 38 - 2.5, width: 5, height: 5))
                    ctx.fillPath()
                }
                // Chimney on the boiler
                ctx.setFillColor(Palette.ironDark.cgColor)
                ctx.fill(CGRect(x: 118, y: 78, width: 26, height: 44))
                ctx.fill(CGRect(x: 110, y: 68, width: 42, height: 12))
                // Eye cluster above the boiler — angry red eyes
                ctx.setFillColor(Palette.spiderEye.cgColor)
                ctx.addEllipse(in: CGRect(x: 96, y: 108, width: 15, height: 15)); ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 122, y: 100, width: 11, height: 11)); ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 76, y: 118, width: 10, height: 10)); ctx.fillPath()
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.addEllipse(in: CGRect(x: 100, y: 111, width: 4, height: 4)); ctx.fillPath()
                // Fangs under the boiler
                ctx.setFillColor(UIColor(hex: 0xE8E4DA).cgColor)
                for fx in [70, 96] as [CGFloat] {
                    let fang = CGMutablePath()
                    fang.move(to: CGPoint(x: fx, y: 224)); fang.addLine(to: CGPoint(x: fx + 7, y: 242)); fang.addLine(to: CGPoint(x: fx + 14, y: 224))
                    fang.closeSubpath()
                    ctx.addPath(fang); ctx.fillPath()
                }
            }
        }
    }
}

/// One-shot particle bursts and flashes. All emitters clean themselves up.
enum Effects {

    /// Set by GameScene from the Options graphics setting: on Low, every
    /// burst emits roughly half as many particles.
    static var lowPower = false

    private static func burst(in parent: SKNode, at position: CGPoint, texture: SKTexture,
                              color: UIColor, count: Int, speed: CGFloat, lifetime: CGFloat,
                              scale: CGFloat, gravity: CGFloat = 0, blend: SKBlendMode = .add,
                              duration: TimeInterval = 0.6) {
        let emitCount = lowPower ? max(1, count / 2) : count
        let emitter = SKEmitterNode()
        emitter.position = position
        emitter.particleTexture = texture
        emitter.particleColor = color
        emitter.particleColorBlendFactor = 1.0
        emitter.numParticlesToEmit = emitCount
        emitter.particleBirthRate = 900
        emitter.particleLifetime = lifetime
        emitter.particleLifetimeRange = lifetime * 0.5
        emitter.particleSpeed = speed
        emitter.particleSpeedRange = speed * 0.6
        emitter.emissionAngleRange = .pi * 2
        emitter.particleScale = scale
        emitter.particleScaleRange = scale * 0.5
        emitter.particleScaleSpeed = -scale / lifetime
        emitter.particleAlphaSpeed = -1.0 / lifetime
        emitter.particleBlendMode = blend
        emitter.yAcceleration = gravity
        emitter.zPosition = 60
        parent.addChild(emitter)
        emitter.run(SKAction.sequence([SKAction.wait(forDuration: duration),
                                       SKAction.removeFromParent()]))
    }

    /// Bright flash + sparks when a bullet leaves the barrel.
    static func muzzleFlash(at position: CGPoint, angle: CGFloat, in parent: SKNode) {
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        glow.size = CGSize(width: 64, height: 64)
        glow.position = position
        glow.blendMode = .add
        glow.zPosition = 55
        glow.zRotation = angle
        parent.addChild(glow)
        glow.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: 1.35, duration: 0.06),
                            SKAction.fadeOut(withDuration: 0.07)]),
            SKAction.removeFromParent()
        ]))
        burst(in: parent, at: position, texture: TextureFactory.spark(),
              color: UIColor(hex: 0xFFD98A), count: 3, speed: 130, lifetime: 0.18,
              scale: 0.35, duration: 0.25)
    }

    /// Orange sparks when a bullet hits a spider.
    static func hitSparks(at position: CGPoint, in parent: SKNode) {
        burst(in: parent, at: position, texture: TextureFactory.softCircle(),
              color: UIColor(hex: 0xFFB347), count: 7, speed: 190, lifetime: 0.3,
              scale: 0.16, gravity: -500, duration: 0.4)
    }

    /// Teal sparkles when a gem is collected.
    static func gemSparkle(at position: CGPoint, in parent: SKNode) {
        burst(in: parent, at: position, texture: TextureFactory.spark(),
              color: Palette.gemCore, count: 8, speed: 120, lifetime: 0.45,
              scale: 0.4, duration: 0.55)
    }

    /// Dark puff when a spider dies.
    static func deathPuff(at position: CGPoint, in parent: SKNode) {
        burst(in: parent, at: position, texture: TextureFactory.softCircle(),
              color: UIColor(hex: 0x4A4258), count: 10, speed: 90, lifetime: 0.55,
              scale: 0.5, blend: .alpha, duration: 0.7)
    }

    /// Green splash when a venom blob lands or is shot down.
    static func venomSplash(at position: CGPoint, in parent: SKNode) {
        burst(in: parent, at: position, texture: TextureFactory.softCircle(),
              color: UIColor(hex: 0x9BE15D), count: 9, speed: 150, lifetime: 0.4,
              scale: 0.22, gravity: -420, blend: .alpha, duration: 0.5)
    }

    /// Big fiery burst for the boss / train destruction.
    static func explosion(at position: CGPoint, in parent: SKNode) {
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFF9A3D), key: "explosion"))
        glow.size = CGSize(width: 340, height: 340)
        glow.position = position
        glow.blendMode = .add
        glow.zPosition = 58
        parent.addChild(glow)
        glow.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: 1.5, duration: 0.35),
                            SKAction.fadeOut(withDuration: 0.4)]),
            SKAction.removeFromParent()
        ]))
        burst(in: parent, at: position, texture: TextureFactory.softCircle(),
              color: UIColor(hex: 0xFF8A3D), count: 26, speed: 320, lifetime: 0.7,
              scale: 0.3, gravity: -160, duration: 0.9)
        burst(in: parent, at: position, texture: TextureFactory.spark(),
              color: UIColor(hex: 0xFFE08A), count: 16, speed: 420, lifetime: 0.5,
              scale: 0.45, gravity: -300, duration: 0.8)
    }
}
