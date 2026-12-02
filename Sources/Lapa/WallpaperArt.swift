import AppKit
import CoreGraphics

/// "Kış akşamı" wallpaper: dusk sky, snowy mountains, pine forest and a small village with lit windows.
/// The bottom-right is kept calm for the tree corner.
final class WallpaperArt {
    let size: CGSize
    private var rng = SeededRNG(state: 0xC0FF_EE12_3456_789B)

    init(size: CGSize) { self.size = size }

    private var W: CGFloat { size.width }
    private var H: CGFloat { size.height }
    private func r(_ range: ClosedRange<CGFloat>) -> CGFloat { CGFloat.random(in: range, using: &rng) }
    private func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }

    func render() -> CGImage {
        let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setLineCap(.round)
        sky(ctx)
        stars(ctx)
        moon(ctx)
        mountains(ctx)
        hills(ctx)
        forest(ctx)
        foreground(ctx)
        return ctx.makeImage()!
    }

    // MARK: Layers

    private func sky(_ ctx: CGContext) {
        let g = CGGradient(colorsSpace: nil, colors: [c(0x081C33), c(0x0E3563), c(0x185FA5), c(0x5E93CB), c(0xC9A9B8)] as CFArray,
                           locations: [0, 0.3, 0.6, 0.85, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: H * 0.38), options: [.drawsAfterEndLocation])
        let glow = CGGradient(colorsSpace: nil, colors: [c(0xF6C9A0, 0.45), c(0xF6C9A0, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: W * 0.4, y: H * 0.38), startRadius: 0,
                               endCenter: CGPoint(x: W * 0.4, y: H * 0.38), endRadius: W * 0.45, options: [])
    }

    private func stars(_ ctx: CGContext) {
        for _ in 0..<260 {
            let y = H * r(0.55...1.0)
            let p = CGPoint(x: r(0...W), y: y)
            let s = H * r(0.0008...0.0022)
            let a = r(0.25...0.95) * (y - H * 0.55) / (H * 0.45)
            ctx.setFillColor(c(0xFFFFFF, a))
            ctx.fillEllipse(in: CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2))
        }
    }

    private func moon(_ ctx: CGContext) {
        let p = CGPoint(x: W * 0.16, y: H * 0.84)
        let rad = H * 0.04
        let g = CGGradient(colorsSpace: nil, colors: [c(0xFAEEDA, 0.35), c(0xFAEEDA, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: p, startRadius: rad, endCenter: p, endRadius: rad * 4, options: [])
        ctx.setFillColor(c(0xFBF3E4))
        ctx.fillEllipse(in: CGRect(x: p.x - rad, y: p.y - rad, width: rad * 2, height: rad * 2))
        ctx.setFillColor(c(0xE8DCC4, 0.6))
        for (dx, dy, s) in [(-0.3, 0.2, 0.22), (0.25, -0.15, 0.16), (0.1, 0.4, 0.1)] as [(CGFloat, CGFloat, CGFloat)] {
            ctx.fillEllipse(in: CGRect(x: p.x + dx * rad - s * rad, y: p.y + dy * rad - s * rad, width: s * rad * 2, height: s * rad * 2))
        }
    }

    /// Natural ridge line via midpoint displacement between a few anchor peaks.
    private func ridge(base: CGFloat, amp: CGFloat, peaks: Int) -> [CGPoint] {
        var pts: [CGPoint] = []
        for i in 0...peaks * 2 {
            let x = W * (CGFloat(i) - 0.5) / CGFloat(peaks * 2 - 1) + r(-W * 0.03...W * 0.03)
            let y = base + (i % 2 == 1 ? amp * r(0.65...1.0) : amp * r(0.15...0.4))
            pts.append(CGPoint(x: x, y: y))
        }
        var rough = amp * 0.22
        for _ in 0..<6 {
            var next: [CGPoint] = []
            for j in 0..<(pts.count - 1) {
                let a = pts[j], b = pts[j + 1]
                next.append(a)
                next.append(CGPoint(x: (a.x + b.x) / 2 + r(-1...1) * (b.x - a.x) * 0.1, y: (a.y + b.y) / 2 + r(-1...1) * rough))
            }
            next.append(pts[pts.count - 1])
            pts = next
            rough *= 0.55
        }
        return pts
    }

    private func mountains(_ ctx: CGContext) {
        let layers: [(CGFloat, CGFloat, Int, UInt32, UInt32, UInt32)] = [
            (H * 0.4, H * 0.24, 3, 0x5D8FC6, 0x4E7FB6, 0xE3ECF6),
            (H * 0.33, H * 0.2, 4, 0x3A6EA8, 0x2E5F96, 0xEDF3FA),
            (H * 0.27, H * 0.14, 5, 0x24538A, 0x1D4677, 0xF4F8FC)
        ]
        for (base, amp, peaks, lit, shade, snow) in layers {
            let pts = ridge(base: base, amp: amp, peaks: peaks)
            let body = CGMutablePath()
            body.move(to: CGPoint(x: -10, y: 0))
            pts.forEach { body.addLine(to: $0) }
            body.addLine(to: CGPoint(x: W + 10, y: 0))
            body.closeSubpath()
            ctx.saveGState()
            ctx.addPath(body)
            ctx.clip()
            let g = CGGradient(colorsSpace: nil, colors: [c(lit), c(shade)] as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: base + amp), end: CGPoint(x: 0, y: base - amp * 0.4),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            // Snow draped from the ridge, deeper near the summits.
            let snowPath = CGMutablePath()
            snowPath.move(to: pts[0])
            pts.forEach { snowPath.addLine(to: $0) }
            for p in pts.reversed() {
                let height = max(0, (p.y - base) / amp - 0.6)
                let depth = amp * height * (0.35 + 0.25 * sin(p.x * 0.05) + 0.15 * sin(p.x * 0.013))
                snowPath.addLine(to: CGPoint(x: p.x, y: p.y - depth))
            }
            snowPath.closeSubpath()
            ctx.addPath(snowPath)
            ctx.setFillColor(c(snow, 0.92))
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    private func hillY(_ x: CGFloat, base: CGFloat, amp: CGFloat, phase: CGFloat) -> CGFloat {
        let u = x / W
        return base + amp * sin(u * .pi * 2.2 + phase) + amp * 0.4 * sin(u * .pi * 5 + phase * 2)
    }

    private func hillPath(base: CGFloat, amp: CGFloat, phase: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        let steps = 60
        for i in 0...steps {
            let u = CGFloat(i) / CGFloat(steps)
            path.addLine(to: CGPoint(x: u * W, y: base + amp * sin(u * .pi * 2.2 + phase) + amp * 0.4 * sin(u * .pi * 5 + phase * 2)))
        }
        path.addLine(to: CGPoint(x: W, y: 0))
        path.closeSubpath()
        return path
    }

    private func hills(_ ctx: CGContext) {
        ctx.addPath(hillPath(base: H * 0.24, amp: H * 0.035, phase: 0.4))
        ctx.setFillColor(c(0xB9CFE6))
        ctx.fillPath()
        ctx.addPath(hillPath(base: H * 0.17, amp: H * 0.03, phase: 2.1))
        ctx.setFillColor(c(0xD9E6F3))
        ctx.fillPath()
    }

    private func pine(_ ctx: CGContext, at p: CGPoint, h: CGFloat, color: UInt32) {
        let w = h * 0.42
        for k in 0..<4 {
            let t = CGFloat(k) / 4
            let y = p.y + h * t * 0.75
            let hw = w * (1 - t * 0.7)
            let path = CGMutablePath()
            path.move(to: CGPoint(x: p.x - hw, y: y))
            path.addLine(to: CGPoint(x: p.x, y: y + h * 0.38))
            path.addLine(to: CGPoint(x: p.x + hw, y: y))
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(c(color))
            ctx.fillPath()
            ctx.setFillColor(c(0xFFFFFF, 0.85))
            ctx.fillEllipse(in: CGRect(x: p.x - hw * 0.9, y: y - h * 0.012, width: hw * 0.7, height: h * 0.05))
        }
    }

    /// A calm treeline: small clusters standing exactly on the back hills, kept away from the tree corner.
    private func forest(_ ctx: CGContext) {
        let clusters: [(CGFloat, Int)] = [(0.06, 7), (0.2, 5), (0.38, 6), (0.52, 4)]
        for (cxf, n) in clusters {
            for k in 0..<n {
                let x = W * (cxf + CGFloat(k) * 0.012 + r(-0.004...0.004))
                let h = H * r(0.035...0.06) * (k == n / 2 ? 1.25 : 1)
                let y = hillY(x, base: H * 0.24, amp: H * 0.035, phase: 0.4) - H * 0.006
                pine(ctx, at: CGPoint(x: x, y: y), h: h, color: 0x163F52)
            }
        }
        for (cxf, n) in [(0.12, 4), (0.3, 3)] as [(CGFloat, Int)] {
            for k in 0..<n {
                let x = W * (cxf + CGFloat(k) * 0.016 + r(-0.004...0.004))
                let y = hillY(x, base: H * 0.17, amp: H * 0.03, phase: 2.1) - H * 0.008
                pine(ctx, at: CGPoint(x: x, y: y), h: H * r(0.06...0.09), color: 0x0B3D2F)
            }
        }
    }

    private func house(_ ctx: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, wall: UInt32) {
        ctx.setFillColor(c(wall))
        ctx.fill(CGRect(x: x, y: y, width: w, height: h))
        ctx.setFillColor(c(0x000000, 0.18))
        ctx.fill(CGRect(x: x + w * 0.62, y: y, width: w * 0.38, height: h))
        // Chimney and smoke.
        ctx.setFillColor(c(0x4A2E1C))
        ctx.fill(CGRect(x: x + w * 0.68, y: y + h + h * 0.2, width: w * 0.1, height: h * 0.45))
        ctx.setStrokeColor(c(0xFFFFFF, 0.22))
        ctx.setLineWidth(w * 0.07)
        ctx.move(to: CGPoint(x: x + w * 0.73, y: y + h * 1.7))
        ctx.addCurve(to: CGPoint(x: x + w * 0.85, y: y + h * 3.0), control1: CGPoint(x: x + w * 0.95, y: y + h * 2.1),
                     control2: CGPoint(x: x + w * 0.55, y: y + h * 2.5))
        ctx.strokePath()
        // Roof with a thick snow layer.
        let roof = CGMutablePath()
        roof.move(to: CGPoint(x: x - w * 0.12, y: y + h))
        roof.addLine(to: CGPoint(x: x + w * 0.5, y: y + h + w * 0.48))
        roof.addLine(to: CGPoint(x: x + w * 1.12, y: y + h))
        roof.closeSubpath()
        ctx.addPath(roof)
        ctx.setFillColor(c(0x3A2A24))
        ctx.fillPath()
        let snow = CGMutablePath()
        snow.move(to: CGPoint(x: x - w * 0.14, y: y + h + w * 0.02))
        snow.addLine(to: CGPoint(x: x + w * 0.5, y: y + h + w * 0.53))
        snow.addLine(to: CGPoint(x: x + w * 1.14, y: y + h + w * 0.02))
        snow.addQuadCurve(to: CGPoint(x: x - w * 0.14, y: y + h + w * 0.02), control: CGPoint(x: x + w * 0.5, y: y + h + w * 0.22))
        ctx.addPath(snow)
        ctx.setFillColor(c(0xF7FAFD))
        ctx.fillPath()
        // Lit windows with a warm glow.
        let cols = max(1, Int(w / (h * 0.42)))
        for i in 0..<cols {
            let wx = x + w * (CGFloat(i) + 0.5) / CGFloat(cols) - h * 0.09
            let wy = y + h * 0.42
            let g = CGGradient(colorsSpace: nil, colors: [c(0xFAC775, 0.55), c(0xFAC775, 0)] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: wx + h * 0.09, y: wy + h * 0.11), startRadius: 0,
                                   endCenter: CGPoint(x: wx + h * 0.09, y: wy + h * 0.11), endRadius: h * 0.5, options: [])
            ctx.setFillColor(c(0xFFD98A))
            ctx.fill(CGRect(x: wx, y: wy, width: h * 0.18, height: h * 0.22))
            ctx.setFillColor(c(0x3A2A24))
            ctx.fill(CGRect(x: wx + h * 0.08, y: wy, width: h * 0.02, height: h * 0.22))
        }
    }

    private func village(_ ctx: CGContext) {
        let houses: [(CGFloat, CGFloat, CGFloat, UInt32)] = [
            (0.2, 0.07, 0.05, 0x7A4A2E), (0.27, 0.055, 0.042, 0x8E5A3C), (0.33, 0.08, 0.06, 0x5E3A26),
            (0.41, 0.06, 0.045, 0x8A5236), (0.47, 0.05, 0.04, 0x6E4430)
        ]
        for (fx, fw, fh, wall) in houses {
            let x = W * fx
            let ground = H * 0.17 + H * 0.03 * sin(fx * .pi * 2.2 + 2.1)
            house(ctx, x: x, y: ground - H * 0.006, w: W * fw * 0.55, h: H * fh, wall: wall)
        }
        // Lantern-lit path.
        for i in 0..<9 {
            let u = CGFloat(i) / 8
            let p = CGPoint(x: W * (0.18 + u * 0.34), y: H * (0.115 + 0.02 * sin(u * 6)))
            let g = CGGradient(colorsSpace: nil, colors: [c(0xFAC775, 0.6), c(0xFAC775, 0)] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: H * 0.018, options: [])
            ctx.setFillColor(c(0xFFE9B8))
            ctx.fillEllipse(in: CGRect(x: p.x - H * 0.003, y: p.y - H * 0.003, width: H * 0.006, height: H * 0.006))
        }
    }

    private func foreground(_ ctx: CGContext) {
        ctx.addPath(hillPath(base: H * 0.085, amp: H * 0.018, phase: 1.2))
        ctx.setFillColor(c(0xEEF4FA))
        ctx.fillPath()
        ctx.addPath(hillPath(base: H * 0.04, amp: H * 0.012, phase: 3.0))
        ctx.setFillColor(c(0xFFFFFF))
        ctx.fillPath()
    }

    /// Writes the wallpaper as PNG and returns its URL.
    func write(to url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: render())
        guard let data = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }
}
