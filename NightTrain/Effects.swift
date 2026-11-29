import SpriteKit
import UIKit

/// Painted sprites shipped in the `Sprites` folder reference (v4 re-art —
/// see DESIGN-FROM-VIDEO.md, the only design source). Every caller falls back
/// to a procedural TextureFactory texture when a sprite is missing, so a
/// missing asset can never crash the game.
enum SpriteTex {

    private static var cache: [String: SKTexture] = [:]

    static func texture(_ name: String) -> SKTexture? {
        if let tex = cache[name] { return tex }
        guard let path = Bundle.main.path(forResource: "Sprites/\(name)", ofType: "png"),
              let image = UIImage(contentsOfFile: path) else { return nil }
        let tex = SKTexture(image: image)
        cache[name] = tex
        return tex
    }
}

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

    /// Mixes two colors (t = 0 → a, t = 1 → b).
    private static func blend(_ a: UIColor, _ b: UIColor, _ t: CGFloat) -> UIColor {
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        b.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        return UIColor(red: ar + (br - ar) * t, green: ag + (bg - ag) * t,
                       blue: ab + (bb - ab) * t, alpha: aa + (ba - aa) * t)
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
                // A handful of 4-point sparkle stars among the dots
                for _ in 0..<7 {
                    let cx = rand(sz.width), cy = rand(sz.height)
                    let r = 3 + rand(4)
                    let star = CGMutablePath()
                    star.move(to: CGPoint(x: cx, y: cy - r))
                    star.addLine(to: CGPoint(x: cx + r * 0.22, y: cy - r * 0.22))
                    star.addLine(to: CGPoint(x: cx + r, y: cy))
                    star.addLine(to: CGPoint(x: cx + r * 0.22, y: cy + r * 0.22))
                    star.addLine(to: CGPoint(x: cx, y: cy + r))
                    star.addLine(to: CGPoint(x: cx - r * 0.22, y: cy + r * 0.22))
                    star.addLine(to: CGPoint(x: cx - r, y: cy))
                    star.addLine(to: CGPoint(x: cx - r * 0.22, y: cy - r * 0.22))
                    star.closeSubpath()
                    ctx.addPath(star)
                    ctx.setFillColor(UIColor.white.withAlphaComponent(0.5 + rand(0.5)).cgColor)
                    ctx.fillPath()
                }
            }
        }
    }

    /// Pale moon disc with layered craters and soft radial shading
    /// (the big halo is a separate additive sprite in Background).
    static func moon() -> SKTexture {
        cached("moon") {
            makeTexture(size: CGSize(width: 120, height: 120)) { ctx, _ in
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 6, y: 6, width: 108, height: 108))
                ctx.clip()
                radialGradient(ctx,
                               colors: [UIColor(hex: 0xFBF7E6), UIColor(hex: 0xF5EFD8), UIColor(hex: 0xD9D2B4)],
                               locations: [0, 0.55, 1],
                               center: CGPoint(x: 42, y: 42), radius: 95)
                // Craters: a darker bowl, a lighter inner floor, a lit rim arc
                for (x, y, r) in [(38, 40, 11), (74, 66, 8), (56, 84, 6), (82, 30, 5),
                                  (30, 68, 4), (66, 44, 3.5)] as [(CGFloat, CGFloat, CGFloat)] {
                    ctx.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                    ctx.setFillColor(UIColor(hex: 0xB9B091).withAlphaComponent(0.38).cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: x - r * 0.7, y: y - r * 0.7, width: r * 1.4, height: r * 1.4))
                    ctx.setFillColor(UIColor(hex: 0xCFC7A8).withAlphaComponent(0.35).cgColor)
                    ctx.fillPath()
                    ctx.addArc(center: CGPoint(x: x, y: y), radius: r,
                               startAngle: .pi * 0.9, endAngle: .pi * 1.7, clockwise: false)
                    ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.35).cgColor)
                    ctx.setLineWidth(1.2)
                    ctx.strokePath()
                }
                ctx.restoreGState()
            }
        }
    }

    /// Pine tree silhouette with two-tone shading: a dark body plus a lighter
    /// blue-green rim light on the moon side (right) and trunk detail.
    static func pine(color: UIColor, key: String) -> SKTexture {
        cached("pine-\(key)") {
            makeTexture(size: CGSize(width: 120, height: 220)) { ctx, _ in
                let rim = blend(color, UIColor(hex: 0x3E7C86), 0.55).shiftedBrightness(by: 0.13)
                // Trunk with a lit edge
                ctx.setFillColor(color.cgColor)
                ctx.fill(CGRect(x: 54, y: 188, width: 12, height: 30))
                ctx.setFillColor(rim.withAlphaComponent(0.8).cgColor)
                ctx.fill(CGRect(x: 62, y: 188, width: 4, height: 30))
                // Three layered branch tiers (image space: y grows downward, top at y=0)
                let tiers: [(CGFloat, CGFloat, CGFloat)] = [(6, 84, 64), (58, 118, 92), (112, 152, 116)]
                for (top, bottom, halfWidth) in tiers {
                    let path = CGMutablePath()
                    path.move(to: CGPoint(x: 60, y: top))
                    path.addLine(to: CGPoint(x: 60 + halfWidth, y: bottom))
                    path.addLine(to: CGPoint(x: 60 - halfWidth, y: bottom))
                    path.closeSubpath()
                    ctx.addPath(path)
                    ctx.setFillColor(color.cgColor)
                    ctx.fillPath()
                    // Rim light: a sliver of the tier's moon side
                    let rimPath = CGMutablePath()
                    rimPath.move(to: CGPoint(x: 60, y: top + 6))
                    rimPath.addLine(to: CGPoint(x: 60 + halfWidth, y: bottom))
                    rimPath.addLine(to: CGPoint(x: 60 + halfWidth * 0.45, y: bottom))
                    rimPath.closeSubpath()
                    ctx.addPath(rimPath)
                    ctx.setFillColor(rim.withAlphaComponent(0.75).cgColor)
                    ctx.fillPath()
                    // Bright fringe along the tier's lower edge
                    ctx.setStrokeColor(rim.withAlphaComponent(0.5).cgColor)
                    ctx.setLineWidth(2)
                    ctx.move(to: CGPoint(x: 60 - halfWidth + 3, y: bottom - 1))
                    ctx.addLine(to: CGPoint(x: 60 + halfWidth - 3, y: bottom - 1))
                    ctx.strokePath()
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
                // Snow caps on the two highest peaks
                ctx.setFillColor(UIColor.white.withAlphaComponent(0.5).cgColor)
                for (px, py, w) in [(CGFloat(78), CGFloat(52), CGFloat(13)),
                                    (CGFloat(128), CGFloat(34), CGFloat(15))] {
                    let cap = CGMutablePath()
                    cap.move(to: CGPoint(x: px - w, y: py + w * 0.9))
                    cap.addLine(to: CGPoint(x: px, y: py))
                    cap.addLine(to: CGPoint(x: px + w, y: py + w * 0.9))
                    cap.addLine(to: CGPoint(x: px + w * 0.4, y: py + w * 0.55))
                    cap.addLine(to: CGPoint(x: px, y: py + w * 0.85))
                    cap.addLine(to: CGPoint(x: px - w * 0.4, y: py + w * 0.55))
                    cap.closeSubpath()
                    ctx.addPath(cap)
                    ctx.fillPath()
                }
                // Cool rim light running down the right-hand slopes
                ctx.setStrokeColor(UIColor(hex: 0x9FD8E8).withAlphaComponent(0.20).cgColor)
                ctx.setLineWidth(2.5)
                ctx.move(to: CGPoint(x: 78, y: 52)); ctx.addLine(to: CGPoint(x: 104, y: 96))
                ctx.move(to: CGPoint(x: 128, y: 34)); ctx.addLine(to: CGPoint(x: 156, y: 88))
                ctx.move(to: CGPoint(x: 182, y: 62)); ctx.addLine(to: CGPoint(x: 204, y: 110))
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
                // Rim bolts + a bright highlight arc on the rim
                ctx.setFillColor(Palette.brassLight.cgColor)
                for i in 0..<8 {
                    let a = CGFloat(i) * .pi / 4 + 0.2
                    ctx.addEllipse(in: CGRect(x: c.x + cos(a) * 36 - 2.5, y: c.y + sin(a) * 36 - 2.5,
                                              width: 5, height: 5))
                    ctx.fillPath()
                }
                ctx.addArc(center: c, radius: 41, startAngle: .pi * 1.15, endAngle: .pi * 1.65, clockwise: false)
                ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.25).cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
            }
        }
    }

    /// Collectible gem — v4: the painted GREEN gem from the video; the
    /// procedural teal diamond below stays as the missing-asset fallback.
    static func gem() -> SKTexture {
        if let sprite = SpriteTex.texture("gem_green") { return sprite }
        return cached("gem") {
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

    // MARK: - Atmosphere & train textures (v2.2)

    /// A wide, soft fog bank: overlapping radial puffs, transparent at the edges.
    static func fogBank() -> SKTexture {
        cached("fogBank") {
            makeTexture(size: CGSize(width: 512, height: 128)) { ctx, _ in
                let puffs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                    (110, 74, 120, 0.20), (210, 62, 150, 0.26), (320, 70, 160, 0.26),
                    (420, 76, 120, 0.20), (256, 84, 190, 0.16), (60, 84, 80, 0.14), (462, 86, 80, 0.14)
                ]
                for (x, y, r, a) in puffs {
                    radialGradient(ctx,
                                   colors: [UIColor(hex: 0xDCEBF5).withAlphaComponent(a),
                                            UIColor(hex: 0xDCEBF5).withAlphaComponent(0)],
                                   locations: [0, 1],
                                   center: CGPoint(x: x, y: y), radius: r)
                }
            }
        }
    }

    /// A spider web anchored in the top-left corner of its canvas
    /// (flip the sprite horizontally for the top-right corner).
    static func web() -> SKTexture {
        cached("web") {
            makeTexture(size: CGSize(width: 200, height: 200)) { ctx, _ in
                ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.30).cgColor)
                ctx.setLineWidth(1.4)
                // Radial threads fanning out of the corner
                let spokes: [CGFloat] = [0.06, 0.32, 0.60, 0.90, 1.22]
                var ends: [CGPoint] = []
                for a in spokes {
                    let end = CGPoint(x: cos(a) * 196, y: sin(a) * 196)
                    ends.append(end)
                    ctx.move(to: CGPoint(x: 2, y: 2))
                    ctx.addLine(to: end)
                    ctx.strokePath()
                }
                // Concentric sagging arcs between neighbouring spokes
                for ring in [0.22, 0.42, 0.64, 0.88] as [CGFloat] {
                    for i in 0..<(ends.count - 1) {
                        let p0 = CGPoint(x: ends[i].x * ring, y: ends[i].y * ring)
                        let p1 = CGPoint(x: ends[i + 1].x * ring, y: ends[i + 1].y * ring)
                        let mid = CGPoint(x: (p0.x + p1.x) / 2 * 0.92, y: (p0.y + p1.y) / 2 * 0.92)
                        ctx.move(to: p0)
                        ctx.addQuadCurve(to: p1, control: mid)
                        ctx.strokePath()
                    }
                }
            }
        }
    }

    /// A tuft of grass blades pointing up (foreground framing along the track).
    static func grassTuft(color: UIColor, key: String) -> SKTexture {
        cached("grass-\(key)") {
            makeTexture(size: CGSize(width: 90, height: 70)) { ctx, _ in
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineCap(.round)
                var seed: UInt64 = 0x51AB
                func rand(_ upper: CGFloat) -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return CGFloat((seed >> 33) % 10000) / 10000.0 * upper
                }
                for i in 0..<11 {
                    let baseX = 8 + CGFloat(i) * 7.4 + rand(3)
                    let height = 30 + rand(36)
                    let lean = rand(22) - 11
                    ctx.setLineWidth(2.6 + rand(1.6))
                    ctx.move(to: CGPoint(x: baseX, y: 70))
                    ctx.addQuadCurve(to: CGPoint(x: baseX + lean, y: 70 - height),
                                     control: CGPoint(x: baseX + lean * 0.3, y: 70 - height * 0.6))
                    ctx.strokePath()
                }
            }
        }
    }

    /// Elongated 4-point star burst for muzzle flashes (long points along x).
    static func muzzleStar() -> SKTexture {
        cached("muzzleStar") {
            makeTexture(size: CGSize(width: 96, height: 64)) { ctx, _ in
                let c = CGPoint(x: 48, y: 32)
                let pts: [(CGFloat, CGFloat)] = [(95, 32), (58, 38), (50, 58), (44, 39),
                                                 (4, 34), (40, 28), (43, 6), (50, 26)]
                let path = CGMutablePath()
                path.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
                for p in pts.dropFirst() { path.addLine(to: CGPoint(x: p.0, y: p.1)) }
                path.closeSubpath()
                ctx.addPath(path)
                ctx.setFillColor(UIColor(hex: 0xFFD98A).cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14))
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillPath()
            }
        }
    }

    /// Translucent headlamp beam: bright at the lamp (left), fading out right.
    static func lightCone() -> SKTexture {
        cached("lightCone") {
            makeTexture(size: CGSize(width: 340, height: 190)) { ctx, sz in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0, y: 78))
                path.addLine(to: CGPoint(x: sz.width, y: 8))
                path.addLine(to: CGPoint(x: sz.width, y: sz.height - 4))
                path.addLine(to: CGPoint(x: 0, y: 112))
                path.closeSubpath()
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                linearGradient(ctx,
                               colors: [UIColor(hex: 0xFFD98A).withAlphaComponent(0.34),
                                        UIColor(hex: 0xFFD98A).withAlphaComponent(0.10),
                                        UIColor(hex: 0xFFD98A).withAlphaComponent(0)],
                               locations: [0, 0.5, 1],
                               from: CGPoint(x: 0, y: 0), to: CGPoint(x: sz.width, y: 0))
                ctx.restoreGState()
            }
        }
    }

    /// Full-screen vignette: transparent centre, darkened edges.
    static func vignette(size: CGSize) -> SKTexture {
        cached("vignette-\(Int(size.width))x\(Int(size.height))") {
            makeTexture(size: size) { ctx, sz in
                radialGradient(ctx,
                               colors: [UIColor.black.withAlphaComponent(0),
                                        UIColor.black.withAlphaComponent(0),
                                        UIColor.black.withAlphaComponent(0.52)],
                               locations: [0, 0.55, 1],
                               center: CGPoint(x: sz.width / 2, y: sz.height / 2),
                               radius: sz.width * 0.62)
            }
        }
    }

    /// Soft moonlight wash falling from the top of the screen.
    static func topLight(size: CGSize) -> SKTexture {
        cached("topLight-\(Int(size.width))x\(Int(size.height))") {
            makeTexture(size: size) { ctx, sz in
                linearGradient(ctx,
                               colors: [UIColor(hex: 0xBFD9E8).withAlphaComponent(0.07),
                                        UIColor(hex: 0xBFD9E8).withAlphaComponent(0)],
                               locations: [0, 1],
                               from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: sz.height * 0.55))
            }
        }
    }

    /// Locomotive boiler plate (196x108): vertical iron gradient shading,
    /// brass bands with rivet dots, panel seams and a brass pipe run.
    static func trainBoiler() -> SKTexture {
        cached("trainBoiler") {
            makeTexture(size: CGSize(width: 196, height: 108)) { ctx, sz in
                let body = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: sz.width, height: sz.height),
                                        cornerRadius: 50)
                ctx.saveGState()
                ctx.addPath(body.cgPath)
                ctx.clip()
                linearGradient(ctx, colors: [Palette.ironLight, Palette.ironMid, Palette.ironDark],
                               locations: [0, 0.45, 1],
                               from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: sz.height))
                // Brass bands (x positions match the locomotive layout)
                for bx in [29, 85, 141] as [CGFloat] {
                    ctx.setFillColor(Palette.brass.cgColor)
                    ctx.fill(CGRect(x: bx, y: 0, width: 10, height: sz.height))
                    ctx.setFillColor(UIColor.white.withAlphaComponent(0.18).cgColor)
                    ctx.fill(CGRect(x: bx, y: 0, width: 3, height: sz.height))
                }
                // Rivet dots along each band
                ctx.setFillColor(Palette.brassLight.cgColor)
                for bx in [34, 90, 146] as [CGFloat] {
                    for ry in stride(from: CGFloat(12), through: CGFloat(96), by: 14) {
                        ctx.addEllipse(in: CGRect(x: bx - 2, y: ry - 2, width: 4, height: 4))
                        ctx.fillPath()
                    }
                }
                // Pipe run along the lower third with elbow joints
                ctx.setFillColor(UIColor(hex: 0x8A6A34).cgColor)
                ctx.fill(CGRect(x: 6, y: 76, width: sz.width - 12, height: 7))
                ctx.setFillColor(UIColor.white.withAlphaComponent(0.22).cgColor)
                ctx.fill(CGRect(x: 6, y: 76, width: sz.width - 12, height: 2))
                ctx.setFillColor(Palette.brass.cgColor)
                for jx in [30, 98, 166] as [CGFloat] {
                    ctx.fill(CGRect(x: jx - 3, y: 73, width: 12, height: 13))
                }
                // Panel seam lines
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.25).cgColor)
                ctx.setLineWidth(1.4)
                for sx in [58, 118] as [CGFloat] {
                    ctx.move(to: CGPoint(x: sx, y: 6))
                    ctx.addLine(to: CGPoint(x: sx, y: sz.height - 6))
                    ctx.strokePath()
                }
                ctx.restoreGState()
                ctx.addPath(body.cgPath)
                ctx.setStrokeColor(Palette.ironDark.cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
            }
        }
    }

    // MARK: - Characters

    /// The hero in its hooded costume (v3, toward the approved mockup):
    /// two round ears on the hood, a cream face with OPEN eyes and determined
    /// brows, a shout mouth, an ammo belt across the torso and dark boots.
    static func hero(fur: HeroColor) -> SKTexture {
        cached("hero-\(fur.rawValue)") {
            makeTexture(size: CGSize(width: 150, height: 170)) { ctx, _ in
                let furColor = fur.uiColor
                let dark = fur.darker
                // Two round ears peeking over the top of the hood (drawn first,
                // so the body blob overlaps their lower halves)
                for ex in [46, 104] as [CGFloat] {
                    ctx.addEllipse(in: CGRect(x: ex - 14, y: 10, width: 28, height: 28))
                    ctx.setFillColor(furColor.cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: ex - 14, y: 10, width: 28, height: 28))
                    ctx.setStrokeColor(dark.cgColor)
                    ctx.setLineWidth(2.5)
                    ctx.strokePath()
                    ctx.addEllipse(in: CGRect(x: ex - 7, y: 17, width: 14, height: 14))
                    ctx.setFillColor(dark.withAlphaComponent(0.55).cgColor)
                    ctx.fillPath()
                }
                // Boots (dark, with a pale sole line)
                for bx in [34, 82] as [CGFloat] {
                    let boot = UIBezierPath(roundedRect: CGRect(x: bx, y: 145, width: 34, height: 18),
                                            cornerRadius: 6)
                    ctx.addPath(boot.cgPath)
                    ctx.setFillColor(UIColor(hex: 0x2B2320).cgColor)
                    ctx.fillPath()
                    ctx.setFillColor(UIColor(hex: 0x57493C).cgColor)
                    ctx.fill(CGRect(x: bx + 3, y: 158, width: 28, height: 4))
                }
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
                // Soft radial fur shading: lit from the upper left, deeper at the base
                radialGradient(ctx, colors: [fur.lighter, furColor, dark],
                               locations: [0, 0.5, 1],
                               center: CGPoint(x: 52, y: 44), radius: 128)
                // Darker bottom edge so the body feels grounded and plush
                ctx.addEllipse(in: CGRect(x: 8, y: 118, width: 134, height: 62))
                ctx.setFillColor(dark.withAlphaComponent(0.35).cgColor)
                ctx.fillPath()
                ctx.restoreGState()
                ctx.addPath(path)
                ctx.setStrokeColor(dark.cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
                // Ammo belt: a dark diagonal strap across the torso with
                // gold bullet ticks, clipped to the body silhouette
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                let beltFrom = CGPoint(x: 30, y: 106)
                let beltTo = CGPoint(x: 120, y: 148)
                ctx.setStrokeColor(UIColor(hex: 0x3A2C1E).cgColor)
                ctx.setLineWidth(12)
                ctx.setLineCap(.butt)
                ctx.move(to: beltFrom)
                ctx.addLine(to: beltTo)
                ctx.strokePath()
                ctx.setFillColor(Palette.brassLight.cgColor)
                let beltAngle = atan2(beltTo.y - beltFrom.y, beltTo.x - beltFrom.x)
                for i in 0..<6 {
                    let t = 0.14 + CGFloat(i) * 0.145
                    let bx = beltFrom.x + (beltTo.x - beltFrom.x) * t
                    let by = beltFrom.y + (beltTo.y - beltFrom.y) * t
                    ctx.saveGState()
                    ctx.translateBy(x: bx, y: by)
                    ctx.rotate(by: beltAngle)
                    ctx.fill(CGRect(x: -2.2, y: -5, width: 4.4, height: 10))
                    ctx.restoreGState()
                }
                ctx.restoreGState()
                // Face oval (the window in the hood)
                let faceRect = CGRect(x: 33, y: 44, width: 84, height: 64)
                ctx.addEllipse(in: faceRect)
                ctx.setFillColor(Palette.faceCream.cgColor)
                ctx.fillPath()
                ctx.addEllipse(in: faceRect)
                ctx.setStrokeColor(Palette.faceOutline.withAlphaComponent(0.6).cgColor)
                ctx.setLineWidth(2)
                ctx.strokePath()
                // Cheeks (subtle)
                ctx.setFillColor(Palette.cheek.withAlphaComponent(0.38).cgColor)
                ctx.addEllipse(in: CGRect(x: 41, y: 85, width: 15, height: 9))
                ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 94, y: 85, width: 15, height: 9))
                ctx.fillPath()
                // OPEN eyes: white, dark pupil, bright glint
                for ex in [58, 92] as [CGFloat] {
                    ctx.addEllipse(in: CGRect(x: ex - 6.5, y: 68, width: 13, height: 15))
                    ctx.setFillColor(UIColor.white.cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: ex - 3.4, y: 72.5, width: 6.8, height: 7.6))
                    ctx.setFillColor(Palette.eyeDark.cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: ex - 2.2, y: 71, width: 2.6, height: 2.6))
                    ctx.setFillColor(UIColor.white.cgColor)
                    ctx.fillPath()
                }
                // Determined eyebrows, angled down toward the centre
                ctx.setStrokeColor(Palette.eyeDark.cgColor)
                ctx.setLineWidth(3.6)
                ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: 48, y: 59)); ctx.addLine(to: CGPoint(x: 66, y: 65))
                ctx.strokePath()
                ctx.move(to: CGPoint(x: 102, y: 59)); ctx.addLine(to: CGPoint(x: 84, y: 65))
                ctx.strokePath()
                // Small open shout mouth with tongue
                ctx.addEllipse(in: CGRect(x: 68, y: 88, width: 14, height: 12))
                ctx.setFillColor(Palette.mouth.cgColor)
                ctx.fillPath()
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 68, y: 88, width: 14, height: 12))
                ctx.clip()
                ctx.addEllipse(in: CGRect(x: 70, y: 95, width: 10, height: 6))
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
    /// The eyes glow: a soft halo pass, bright cores, then a white glint dot.
    private static func drawSpiderFace(_ ctx: CGContext, eyeX: CGFloat, eyeY: CGFloat, scale: CGFloat = 1) {
        // Glow halo behind the two main eyes
        ctx.setFillColor(Palette.spiderEye.withAlphaComponent(0.30).cgColor)
        ctx.addEllipse(in: CGRect(x: eyeX - 3 * scale, y: eyeY - 3 * scale, width: 13 * scale, height: 13 * scale))
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: eyeX - 3 * scale, y: eyeY + 9 * scale, width: 13 * scale, height: 13 * scale))
        ctx.fillPath()
        // Eye cores
        ctx.setFillColor(Palette.spiderEye.cgColor)
        ctx.addEllipse(in: CGRect(x: eyeX, y: eyeY, width: 7 * scale, height: 7 * scale))
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: eyeX, y: eyeY + 12 * scale, width: 7 * scale, height: 7 * scale))
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: eyeX + 9 * scale, y: eyeY + 5 * scale, width: 5 * scale, height: 5 * scale))
        ctx.fillPath()
        // White glints
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.addEllipse(in: CGRect(x: eyeX + 1.2 * scale, y: eyeY + 1.2 * scale, width: 2.2 * scale, height: 2.2 * scale))
        ctx.fillPath()
        ctx.addEllipse(in: CGRect(x: eyeX + 1.2 * scale, y: eyeY + 13.2 * scale, width: 2.2 * scale, height: 2.2 * scale))
        ctx.fillPath()
        // Metal fangs
        ctx.setFillColor(UIColor(hex: 0xCFC9BC).cgColor)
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

    /// Giant mechanical spider-train boss body: an iron/brass armored shell
    /// fused with a locomotive boiler front. Faces LEFT. Panel lines, rivets,
    /// shell spikes, glowing purple seams and two big angry purple eyes.
    /// Legs / chimney smoke / lantern are separate nodes in Boss.swift.
    static func bossBody() -> SKTexture {
        cached("bossBody") {
            makeTexture(size: CGSize(width: 440, height: 330)) { ctx, _ in
                // --- Armored abdomen shell (right / rear) ---
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 150, y: 55, width: 270, height: 220))
                ctx.clip()
                radialGradient(ctx, colors: [UIColor(hex: 0x554B66), Palette.spiderBody, Palette.spiderDark],
                               locations: [0, 0.5, 1], center: CGPoint(x: 250, y: 120), radius: 190)
                // Overlapping shell plates across the back
                for (px, py, w, h, tone) in [(196, 66, 130, 84, 0x3A3F47), (286, 60, 120, 92, 0x2E333B),
                                             (356, 78, 96, 84, 0x3A3F47)] as [(CGFloat, CGFloat, CGFloat, CGFloat, UInt32)] {
                    ctx.addEllipse(in: CGRect(x: px, y: py, width: w, height: h))
                    ctx.setFillColor(UIColor(hex: tone).withAlphaComponent(0.55).cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: px, y: py, width: w, height: h))
                    ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.30).cgColor)
                    ctx.setLineWidth(2)
                    ctx.strokePath()
                }
                // Panel seam arcs
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.35).cgColor)
                ctx.setLineWidth(2.5)
                for (cx, cy, r) in [(285, 165, 118), (285, 165, 84)] as [(CGFloat, CGFloat, CGFloat)] {
                    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r,
                               startAngle: -.pi * 0.85, endAngle: .pi * 0.85, clockwise: true)
                    ctx.strokePath()
                }
                // Glowing purple seams between the plates
                for (cx, cy, r) in [(285, 165, 101), (285, 165, 66)] as [(CGFloat, CGFloat, CGFloat)] {
                    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r,
                               startAngle: -.pi * 0.8, endAngle: .pi * 0.8, clockwise: true)
                    ctx.setStrokeColor(UIColor(hex: 0x9B59D0).withAlphaComponent(0.28).cgColor)
                    ctx.setLineWidth(6)
                    ctx.strokePath()
                    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r,
                               startAngle: -.pi * 0.8, endAngle: .pi * 0.8, clockwise: true)
                    ctx.setStrokeColor(UIColor(hex: 0xC77DFF).withAlphaComponent(0.8).cgColor)
                    ctx.setLineWidth(2)
                    ctx.strokePath()
                }
                // Rivets around the shell rim
                ctx.setFillColor(Palette.brassLight.cgColor)
                for i in 0..<10 {
                    let a = CGFloat(i) / 10 * .pi * 2 + 0.3
                    ctx.addEllipse(in: CGRect(x: 285 + cos(a) * 122 - 3, y: 165 + sin(a) * 96 - 3, width: 6, height: 6))
                    ctx.fillPath()
                }
                ctx.restoreGState()
                ctx.addEllipse(in: CGRect(x: 150, y: 55, width: 270, height: 220))
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.35).cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
                // Pale scratch scars raked across the shell plates
                ctx.setStrokeColor(UIColor(hex: 0xD8D2C4).withAlphaComponent(0.20).cgColor)
                ctx.setLineWidth(3.5)
                ctx.setLineCap(.round)
                for (cx, cy, r, a0, a1) in [(CGFloat(310), CGFloat(150), CGFloat(34), CGFloat(-2.4), CGFloat(-1.5)),
                                            (CGFloat(318), CGFloat(158), CGFloat(40), CGFloat(-2.3), CGFloat(-1.6)),
                                            (CGFloat(368), CGFloat(196), CGFloat(24), CGFloat(2.6), CGFloat(3.4))] {
                    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r,
                               startAngle: a0, endAngle: a1, clockwise: false)
                    ctx.strokePath()
                }
                // Spikes along the shell's top rim
                ctx.setFillColor(Palette.ironDark.cgColor)
                ctx.setStrokeColor(Palette.ironLight.cgColor)
                ctx.setLineWidth(1.5)
                for (sx, sy, sw, sh) in [(178, 84, 16, 20), (206, 66, 20, 26), (258, 52, 24, 32), (314, 52, 24, 30),
                                         (366, 64, 20, 24), (398, 88, 16, 18)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                    let spike = CGMutablePath()
                    spike.move(to: CGPoint(x: sx, y: sy))
                    spike.addLine(to: CGPoint(x: sx + sw / 2, y: sy - sh))
                    spike.addLine(to: CGPoint(x: sx + sw, y: sy))
                    spike.closeSubpath()
                    ctx.addPath(spike)
                    ctx.fillPath()
                    ctx.addPath(spike)
                    ctx.strokePath()
                }
                // --- Thorax: dark iron with panel lines ---
                ctx.addEllipse(in: CGRect(x: 92, y: 96, width: 130, height: 140))
                ctx.setFillColor(Palette.spiderDark.cgColor)
                ctx.fillPath()
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.4).cgColor)
                ctx.setLineWidth(2)
                ctx.move(to: CGPoint(x: 108, y: 150)); ctx.addLine(to: CGPoint(x: 206, y: 150)); ctx.strokePath()
                ctx.move(to: CGPoint(x: 112, y: 196)); ctx.addLine(to: CGPoint(x: 202, y: 196)); ctx.strokePath()
                ctx.setFillColor(Palette.brassLight.cgColor)
                for (rx, ry) in [(116, 138), (198, 138), (116, 208), (198, 208)] as [(CGFloat, CGFloat)] {
                    ctx.addEllipse(in: CGRect(x: rx - 2.5, y: ry - 2.5, width: 5, height: 5))
                    ctx.fillPath()
                }
                // --- Boiler fused to the front (left): iron cylinder, brass bands ---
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
                // Purple glow seam along the boiler's lower edge
                ctx.setStrokeColor(UIColor(hex: 0xC77DFF).withAlphaComponent(0.55).cgColor)
                ctx.setLineWidth(2.5)
                ctx.move(to: CGPoint(x: 26, y: boiler.maxY - 7))
                ctx.addLine(to: CGPoint(x: boiler.maxX - 10, y: boiler.maxY - 7))
                ctx.strokePath()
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
                // Chimney on the boiler (smoke emitter lives in Boss.swift)
                ctx.setFillColor(Palette.ironDark.cgColor)
                ctx.fill(CGRect(x: 118, y: 78, width: 26, height: 44))
                ctx.fill(CGRect(x: 110, y: 68, width: 42, height: 12))
                // --- Two big glowing PURPLE eyes with angry angled brows ---
                for (ex, ey, r) in [(CGFloat(88), CGFloat(102), CGFloat(17)),
                                    (CGFloat(130), CGFloat(94), CGFloat(13))] {
                    ctx.addEllipse(in: CGRect(x: ex - r * 1.9, y: ey - r * 1.9, width: r * 3.8, height: r * 3.8))
                    ctx.setFillColor(UIColor(hex: 0x9B59D0).withAlphaComponent(0.30).cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: ex - r, y: ey - r, width: r * 2, height: r * 2))
                    ctx.setFillColor(UIColor(hex: 0xB26BFF).cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: ex - r * 0.45, y: ey - r * 0.45, width: r * 0.9, height: r * 0.9))
                    ctx.setFillColor(UIColor(hex: 0xE3B8FF).cgColor)
                    ctx.fillPath()
                    ctx.addEllipse(in: CGRect(x: ex - r * 0.55, y: ey - r * 0.6, width: r * 0.34, height: r * 0.34))
                    ctx.setFillColor(UIColor.white.cgColor)
                    ctx.fillPath()
                }
                // Angry brows slanting steeply down toward the centre
                ctx.setStrokeColor(UIColor(hex: 0x120E18).cgColor)
                ctx.setLineWidth(10.5)
                ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: 58, y: 68)); ctx.addLine(to: CGPoint(x: 106, y: 92)); ctx.strokePath()
                ctx.move(to: CGPoint(x: 160, y: 60)); ctx.addLine(to: CGPoint(x: 120, y: 84)); ctx.strokePath()
                // Small red secondary eyes beneath
                ctx.setFillColor(Palette.spiderEye.cgColor)
                ctx.addEllipse(in: CGRect(x: 98, y: 128, width: 8, height: 8)); ctx.fillPath()
                ctx.addEllipse(in: CGRect(x: 120, y: 132, width: 7, height: 7)); ctx.fillPath()
                // Glowing dark-red mouth interior under the boiler
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: 28, y: 208, width: 138, height: 54))
                ctx.clip()
                radialGradient(ctx,
                               colors: [UIColor(hex: 0x8A1420).withAlphaComponent(0.9),
                                        UIColor(hex: 0x4A0A10).withAlphaComponent(0.95),
                                        UIColor(hex: 0x2A0508).withAlphaComponent(1)],
                               locations: [0, 0.55, 1],
                               center: CGPoint(x: 96, y: 234), radius: 72)
                ctx.restoreGState()
                // Row of lower teeth pointing up from the jaw line
                ctx.setFillColor(UIColor(hex: 0xCFC9BC).cgColor)
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.3).cgColor)
                ctx.setLineWidth(1.2)
                for tx in stride(from: CGFloat(46), through: CGFloat(148), by: 14.5) {
                    let tooth = CGMutablePath()
                    tooth.move(to: CGPoint(x: tx, y: 258)); tooth.addLine(to: CGPoint(x: tx + 5, y: 240)); tooth.addLine(to: CGPoint(x: tx + 10, y: 258))
                    tooth.closeSubpath()
                    ctx.addPath(tooth); ctx.fillPath()
                    ctx.addPath(tooth); ctx.strokePath()
                }
                // Big upper fangs hanging over the mouth
                ctx.setFillColor(UIColor(hex: 0xCFC9BC).cgColor)
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.3).cgColor)
                ctx.setLineWidth(1.5)
                for fx in [54, 90, 124] as [CGFloat] {
                    let fang = CGMutablePath()
                    fang.move(to: CGPoint(x: fx, y: 220)); fang.addLine(to: CGPoint(x: fx + 9, y: 264)); fang.addLine(to: CGPoint(x: fx + 19, y: 220))
                    fang.closeSubpath()
                    ctx.addPath(fang); ctx.fillPath()
                    ctx.addPath(fang); ctx.strokePath()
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

    /// Star-burst flash + sparks when a bullet leaves the barrel.
    static func muzzleFlash(at position: CGPoint, angle: CGFloat, in parent: SKNode) {
        let star = SKSpriteNode(texture: TextureFactory.muzzleStar())
        star.size = CGSize(width: 62, height: 42)
        star.position = position
        star.blendMode = .add
        star.zPosition = 55
        star.zRotation = angle
        parent.addChild(star)
        star.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: 1.3, duration: 0.05),
                            SKAction.fadeOut(withDuration: 0.07)]),
            SKAction.removeFromParent()
        ]))
        let glow = SKSpriteNode(texture: TextureFactory.radialGlow(color: UIColor(hex: 0xFFC46B), key: "warm"))
        glow.size = CGSize(width: 42, height: 42)
        glow.position = position
        glow.blendMode = .add
        glow.zPosition = 54
        parent.addChild(glow)
        glow.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: 1.3, duration: 0.05),
                            SKAction.fadeOut(withDuration: 0.06)]),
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

    /// Dark crimson blood burst when a spider or the boss is hit / killed.
    /// Non-additive droplets under gravity; `intensity` scales the count
    /// (deaths pass ~1.8). Halved again on Low graphics via `burst`.
    static func bloodBurst(at position: CGPoint, in parent: SKNode, intensity: CGFloat = 1) {
        burst(in: parent, at: position, texture: TextureFactory.softCircle(),
              color: UIColor(hex: 0x7E1220), count: Int(9 * intensity), speed: 185, lifetime: 0.42,
              scale: 0.20, gravity: -720, blend: .alpha, duration: 0.55)
        burst(in: parent, at: position, texture: TextureFactory.softCircle(),
              color: UIColor(hex: 0xA31624), count: Int(5 * intensity), speed: 115, lifetime: 0.5,
              scale: 0.30, gravity: -720, blend: .alpha, duration: 0.6)
    }

    /// Teal sparkles when a gem is collected.
    static func gemSparkle(at position: CGPoint, in parent: SKNode) {
        burst(in: parent, at: position, texture: TextureFactory.spark(),
              color: Palette.gemCore, count: 8, speed: 120, lifetime: 0.45,
              scale: 0.4, duration: 0.55)
    }

    /// Pale soul-wisps that rise and sway away from a kill.
    static func soulWisps(at position: CGPoint, in parent: SKNode) {
        let count = lowPower ? 1 : 3
        let colors = [UIColor(hex: 0xB8F1E4), UIColor(hex: 0xC9B8F1), UIColor(hex: 0xF1E4B8)]
        for i in 0..<count {
            let wisp = SKSpriteNode(texture: TextureFactory.softCircle())
            let wispSize = CGFloat.random(in: 13...20)
            wisp.size = CGSize(width: wispSize, height: wispSize)
            wisp.color = colors[i % colors.count]
            wisp.colorBlendFactor = 1.0
            wisp.blendMode = .add
            wisp.position = CGPoint(x: position.x + CGFloat(i - 1) * 16 + CGFloat.random(in: -5...5),
                                    y: position.y + CGFloat.random(in: -4...8))
            wisp.zPosition = 62
            wisp.alpha = 0.85
            parent.addChild(wisp)
            let rise = SKAction.moveBy(x: CGFloat.random(in: -8...8),
                                       y: CGFloat.random(in: 55...85),
                                       duration: Double.random(in: 0.7...1.0))
            rise.timingMode = .easeOut
            wisp.run(SKAction.sequence([
                SKAction.group([rise, SKAction.fadeOut(withDuration: 0.95),
                                SKAction.scale(to: 0.4, duration: 0.95)]),
                SKAction.removeFromParent()
            ]))
        }
    }

    /// Leaves a trail of tiny fading sparkles behind a flying node (gem pickups).
    static func attachSparkleTrail(to node: SKNode, duration: TimeInterval = 0.7) {
        guard !lowPower, let parent = node.parent else { return }
        let spawn = SKAction.run {
            let spark = SKSpriteNode(texture: TextureFactory.spark())
            let sparkSize = CGFloat.random(in: 8...13)
            spark.size = CGSize(width: sparkSize, height: sparkSize)
            spark.position = node.position
            spark.zPosition = node.zPosition - 1
            spark.blendMode = .add
            spark.alpha = 0.9
            parent.addChild(spark)
            spark.run(SKAction.sequence([
                SKAction.group([SKAction.fadeOut(withDuration: 0.3),
                                SKAction.scale(to: 0.3, duration: 0.3),
                                SKAction.moveBy(x: CGFloat.random(in: -6...6), y: -10, duration: 0.3)]),
                SKAction.removeFromParent()
            ]))
        }
        let steps = max(1, Int(duration / 0.05))
        node.run(SKAction.repeat(SKAction.sequence([spawn, SKAction.wait(forDuration: 0.05)]), count: steps),
                 withKey: "sparkleTrail")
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
