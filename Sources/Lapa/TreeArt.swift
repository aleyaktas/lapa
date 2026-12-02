import AppKit
import CoreGraphics

struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

private func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

private func mix(_ a: UInt32, _ b: UInt32, _ t: CGFloat, alpha: CGFloat = 1) -> CGColor {
    func ch(_ v: UInt32, _ s: UInt32) -> CGFloat { CGFloat((v >> s) & 0xFF) / 255 }
    let t = max(0, min(1, t))
    return CGColor(srgbRed: ch(a, 16) + (ch(b, 16) - ch(a, 16)) * t,
                   green: ch(a, 8) + (ch(b, 8) - ch(a, 8)) * t,
                   blue: ch(a, 0) + (ch(b, 0) - ch(a, 0)) * t, alpha: alpha)
}

/// Paints a realistic decorated fir into a bitmap once; lights and the star glow are animated on top by TreeScene.
final class TreeArt {
    let size: CGSize
    let scale: CGFloat
    private var rng = SeededRNG(state: 0x9E37_79B9_7F4A_7C15)

    private(set) var lights: [CGPoint] = []
    private(set) var starCenter: CGPoint = .zero
    private(set) var starRadius: CGFloat = 0
    /// Where the sleeping cat sits (scene coordinates) and where the mug's steam starts.
    let catFrame: CGRect
    let mugTop: CGPoint
    /// The app icon leaves the cat's cushion out.
    var showsCushion = true

    private let baseY: CGFloat
    private let topY: CGFloat
    private let cx: CGFloat
    private let maxHalf: CGFloat
    private var treeH: CGFloat { topY - baseY }
    private var ornaments: [(CGPoint, CGFloat)] = []

    init(size: CGSize, scale: CGFloat) {
        self.size = size
        self.scale = scale
        baseY = size.height * 0.14
        topY = size.height * 0.87
        cx = size.width * 0.70
        maxHalf = (size.height * 0.73) * 0.42
        let cw = size.width * 0.22
        catFrame = CGRect(x: size.width * 0.27 - cw * 0.5, y: size.height * 0.075, width: cw, height: cw * 0.62)
        mugTop = CGPoint(x: size.width * 0.42, y: size.height * 0.035 + size.width * 0.05)
    }

    private func r(_ range: ClosedRange<CGFloat>) -> CGFloat { CGFloat.random(in: range, using: &rng) }
    private func chance(_ p: CGFloat) -> Bool { r(0...1) < p }

    private func halfWidth(at y: CGFloat) -> CGFloat {
        let t = (y - baseY) / treeH
        guard t >= 0, t <= 1 else { return 0 }
        return maxHalf * pow(1 - t, 1.05) * (0.94 + 0.06 * sin(t * 37)) + treeH * 0.012
    }

    func render() -> CGImage {
        let w = Int(size.width * scale), h = Int(size.height * scale)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: scale, y: scale)
        ctx.setLineCap(.round)
        ctx.interpolationQuality = .high

        drawTrunk(ctx)
        drawBaseCone(ctx)
        drawFronds(ctx, front: false)
        placeOrnaments()
        drawOrnaments(ctx, range: 0..<(ornaments.count / 3))
        drawFronds(ctx, front: true)
        drawTuft(ctx)
        drawOrnaments(ctx, range: (ornaments.count / 3)..<ornaments.count)
        drawStar(ctx)
        drawSnowMound(ctx)
        drawGifts(ctx)
        if showsCushion { drawCushion(ctx) }
        sampleLights()
        return ctx.makeImage()!
    }

    // MARK: Tree body

    private func drawTrunk(_ ctx: CGContext) {
        let tw = treeH * 0.07
        let rect = CGRect(x: cx - tw / 2, y: baseY - treeH * 0.06, width: tw, height: treeH * 0.14)
        ctx.saveGState()
        ctx.addRect(rect)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [rgb(0x3B2410), rgb(0x6B4423), rgb(0x3B2410)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: rect.minX, y: 0), end: CGPoint(x: rect.maxX, y: 0), options: [])
        ctx.restoreGState()
    }

    private func drawBaseCone(_ ctx: CGContext) {
        let path = CGMutablePath()
        let steps = 60
        for i in 0...steps {
            let y = baseY + treeH * 0.93 * CGFloat(i) / CGFloat(steps)
            let p = CGPoint(x: cx - halfWidth(at: y) * 0.86, y: y)
            i == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        for i in stride(from: steps, through: 0, by: -1) {
            let y = baseY + treeH * 0.93 * CGFloat(i) / CGFloat(steps)
            path.addLine(to: CGPoint(x: cx + halfWidth(at: y) * 0.86, y: y))
        }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(rgb(0x0B3D2F))
        ctx.fillPath()
    }

    /// Fuller fir: drooping branch clusters in four depth passes (dark interior to light tips), like a hand-painted tree.
    private func drawFronds(_ ctx: CGContext, front: Bool) {
        let passes: [(UInt32, UInt32, CGFloat)] = front
            ? [(0x0F6E56, 0x168060, 1.0), (0x1D9E75, 0x2DB083, 0.42)]
            : [(0x04342C, 0x06402F, 1.0), (0x085041, 0x0B5C48, 1.0)]
        let rows = 44
        for (pi, pass) in passes.enumerated() {
            for row in 0..<rows {
                let t = CGFloat(row) / CGFloat(rows - 1) * 0.985
                let y = baseY + t * treeH
                let hw = halfWidth(at: y)
                let n = Int(2 + hw / (treeH * 0.04))
                for _ in 0..<n {
                    if !chance(pass.2) { continue }
                    let spread: CGFloat = (front && pi == 1) ? 0.9 : 1.0
                    let x = cx + r(-1...1) * hw * spread
                    let dir: CGFloat = x < cx ? -1 : 1
                    let scaleT = 1 - t * 0.45
                    let len = treeH * r(0.05...0.1) * scaleT
                    let dy = treeH * r(0.028...0.058) * scaleT
                    let start = CGPoint(x: x, y: y + r(-1...1) * treeH * 0.008)
                    leaf(ctx, start, dir: dir, len: len, dy: dy, base: pass.0, tip: pass.1)
                    if front && pi == 1 && chance(0.3) {
                        let tipP = CGPoint(x: start.x + dir * len * 0.85, y: start.y - dy * 0.75)
                        snowClump(ctx, at: CGPoint(x: tipP.x, y: tipP.y + dy * 0.35), size: len * r(0.35...0.55))
                    }
                }
            }
        }
    }

    /// One drooping branch cluster with a soft needle edge.
    private func leaf(_ ctx: CGContext, _ p: CGPoint, dir: CGFloat, len: CGFloat, dy: CGFloat, base: UInt32, tip: UInt32) {
        let end = CGPoint(x: p.x + dir * len, y: p.y - dy)
        let back = CGPoint(x: end.x - dir * len * 0.9, y: end.y + dy * 0.5)
        let path = CGMutablePath()
        path.move(to: p)
        path.addQuadCurve(to: end, control: CGPoint(x: p.x + dir * len * 0.5, y: p.y + len * 0.08))
        path.addQuadCurve(to: back, control: CGPoint(x: end.x - dir * len * 0.35, y: end.y + len * 0.04))
        path.closeSubpath()
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [rgb(base), rgb(tip)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: p, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
        // Needle fringe along the lower edge.
        ctx.setStrokeColor(rgb(tip, 0.75))
        ctx.setLineWidth(max(0.5, len * 0.025))
        let steps = 7
        for k in 1..<steps {
            let u = CGFloat(k) / CGFloat(steps)
            let bx = p.x + (end.x - p.x) * u
            let by = p.y + (end.y - p.y) * u - len * 0.02
            ctx.move(to: CGPoint(x: bx, y: by))
            ctx.addLine(to: CGPoint(x: bx + dir * len * 0.07, y: by - len * 0.1))
        }
        ctx.strokePath()
    }

    private func drawTuft(_ ctx: CGContext) {
        let root = CGPoint(x: cx, y: topY - treeH * 0.035)
        for i in 0..<10 {
            let dir: CGFloat = i % 2 == 0 ? -1 : 1
            let len = treeH * r(0.03...0.05)
            let start = CGPoint(x: root.x + dir * r(0...treeH * 0.01), y: root.y + r(-0.01...0.03) * treeH)
            leaf(ctx, start, dir: dir, len: len, dy: len * r(0.25...0.5), base: 0x0F6E56, tip: 0x2DB083)
        }
    }

    private func snowClump(_ ctx: CGContext, at p: CGPoint, size s: CGFloat) {
        let blobs = Int(r(3...5))
        var parts: [CGRect] = []
        for _ in 0..<blobs {
            let w = s * r(0.45...0.8), h = w * r(0.45...0.65)
            parts.append(CGRect(x: p.x + r(-s * 0.45...s * 0.15), y: p.y + r(-s * 0.12...s * 0.12), width: w, height: h))
        }
        ctx.setFillColor(rgb(0xA9BED6, 0.5))
        for b in parts { ctx.fillEllipse(in: b.offsetBy(dx: 0, dy: -s * 0.08)) }
        ctx.setFillColor(rgb(0xFFFFFF, 0.96))
        for b in parts { ctx.fillEllipse(in: b) }
    }

    // MARK: Decorations

    private func placeOrnaments() {
        var tries = 0
        while ornaments.count < 10, tries < 4000 {
            tries += 1
            let t = r(0.06...0.8)
            let y = baseY + t * treeH
            let hw = halfWidth(at: y) * 0.82
            let x = cx + r(-hw...hw)
            let rad = treeH * r(0.026...0.036) * (1 - t * 0.35)
            if ornaments.contains(where: { hypot($0.0.x - x, $0.0.y - y) < $0.1 + rad + treeH * 0.08 }) { continue }
            ornaments.append((CGPoint(x: x, y: y), rad))
        }
    }

    private enum Ornament { case bauble, bell, icicle, pinecone, bow, snowflake, woodStar, cat }

    private func drawOrnaments(_ ctx: CGContext, range: Range<Int>) {
        let kinds: [Ornament] = [.bauble, .bell, .icicle, .bauble, .pinecone, .bow, .bauble, .snowflake, .cat, .woodStar]
        let colors: [UInt32] = [0xA32D2D, 0xD9A441, 0xE9DCC4, 0x7A1E2B]
        for i in range {
            let (c, rad) = ornaments[i]
            switch kinds[i % kinds.count] {
            case .bauble: drawBauble(ctx, center: c, r: rad, base: colors[i % colors.count])
            case .bell: drawBell(ctx, c, rad)
            case .icicle: drawIcicle(ctx, c, rad)
            case .pinecone: drawPinecone(ctx, c, rad)
            case .bow: drawBow(ctx, c, rad)
            case .snowflake: drawSnowflakeOrnament(ctx, c, rad)
            case .woodStar: drawWoodStar(ctx, c, rad)
            case .cat: drawCatOrnament(ctx, c, rad)
            }
        }
    }

    private func hang(_ ctx: CGContext, from top: CGPoint, _ rad: CGFloat) {
        ctx.setStrokeColor(rgb(0xD9A441, 0.9))
        ctx.setLineWidth(max(0.5, rad * 0.06))
        ctx.move(to: top)
        ctx.addLine(to: CGPoint(x: top.x + rad * 0.1, y: top.y + rad * 0.9))
        ctx.strokePath()
    }

    private func fill(_ ctx: CGContext, _ path: CGPath, _ colors: [CGColor], from a: CGPoint, to b: CGPoint) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    private func drawBell(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        hang(ctx, from: CGPoint(x: c.x, y: c.y + r * 1.0), r)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: c.x - r * 0.25, y: c.y + r))
        p.addQuadCurve(to: CGPoint(x: c.x - r * 1.05, y: c.y - r * 0.75), control: CGPoint(x: c.x - r * 0.55, y: c.y - r * 0.1))
        p.addQuadCurve(to: CGPoint(x: c.x + r * 1.05, y: c.y - r * 0.75), control: CGPoint(x: c.x, y: c.y - r * 1.0))
        p.addQuadCurve(to: CGPoint(x: c.x + r * 0.25, y: c.y + r), control: CGPoint(x: c.x + r * 0.55, y: c.y - r * 0.1))
        p.closeSubpath()
        fill(ctx, p, [rgb(0x8A6420), rgb(0xF6DC93), rgb(0xD9A441), rgb(0x7A5518)],
             from: CGPoint(x: c.x - r, y: c.y), to: CGPoint(x: c.x + r, y: c.y))
        ctx.setFillColor(rgb(0x7A5518))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.22, y: c.y - r * 1.05, width: r * 0.44, height: r * 0.4))
        ctx.setFillColor(rgb(0xA32D2D))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.3, y: c.y + r * 0.75, width: r * 0.6, height: r * 0.35))
    }

    private func drawIcicle(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        hang(ctx, from: CGPoint(x: c.x, y: c.y + r * 0.9), r)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: c.x - r * 0.38, y: c.y + r * 0.9))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r * 2.4), control: CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.6))
        p.addQuadCurve(to: CGPoint(x: c.x + r * 0.38, y: c.y + r * 0.9), control: CGPoint(x: c.x + r * 0.3, y: c.y - r * 0.6))
        p.closeSubpath()
        fill(ctx, p, [rgb(0xE6F1FB, 0.95), rgb(0x85B7EB, 0.75), rgb(0xFFFFFF, 0.9)],
             from: CGPoint(x: c.x - r * 0.4, y: c.y), to: CGPoint(x: c.x + r * 0.4, y: c.y))
        ctx.setStrokeColor(rgb(0xFFFFFF, 0.85))
        ctx.setLineWidth(r * 0.08)
        ctx.move(to: CGPoint(x: c.x - r * 0.12, y: c.y + r * 0.6))
        ctx.addLine(to: CGPoint(x: c.x - r * 0.04, y: c.y - r * 1.3))
        ctx.strokePath()
    }

    private func drawPinecone(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        hang(ctx, from: CGPoint(x: c.x, y: c.y + r * 1.2), r)
        let body = CGRect(x: c.x - r * 0.62, y: c.y - r * 1.2, width: r * 1.24, height: r * 2.4)
        fill(ctx, CGPath(ellipseIn: body, transform: nil), [rgb(0x8A5A2B), rgb(0x5C3A1A)], from: CGPoint(x: c.x, y: body.maxY), to: CGPoint(x: c.x, y: body.minY))
        ctx.setStrokeColor(rgb(0x3B2410, 0.8))
        ctx.setLineWidth(r * 0.07)
        for row in 0..<6 {
            let y = body.minY + body.height * (0.12 + CGFloat(row) * 0.15)
            let w = body.width * 0.5 * sin(.pi * (0.12 + CGFloat(row) * 0.15))
            for k in stride(from: -1.0, through: 1.0, by: 1.0) {
                let x = c.x + CGFloat(k) * w * 0.55 + (row % 2 == 0 ? w * 0.25 : 0)
                ctx.addArc(center: CGPoint(x: x, y: y), radius: r * 0.2, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false)
                ctx.strokePath()
            }
        }
        ctx.setFillColor(rgb(0xFFFFFF, 0.95))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.55, y: body.maxY - r * 0.55, width: r * 1.1, height: r * 0.5))
    }

    private func drawBow(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        let red = [rgb(0x7A1E1E), rgb(0xC9504B), rgb(0x8E2626)]
        for sign in [CGFloat(-1), 1] {
            let tail = CGMutablePath()
            tail.move(to: c)
            tail.addLine(to: CGPoint(x: c.x + sign * r * 0.75, y: c.y - r * 1.5))
            tail.addLine(to: CGPoint(x: c.x + sign * r * 0.35, y: c.y - r * 1.25))
            tail.addLine(to: CGPoint(x: c.x + sign * r * 0.15, y: c.y - r * 1.5))
            tail.closeSubpath()
            fill(ctx, tail, red, from: CGPoint(x: c.x - r, y: c.y), to: CGPoint(x: c.x + r, y: c.y))
            let loop = CGPath(ellipseIn: CGRect(x: sign > 0 ? c.x : c.x - r * 1.2, y: c.y - r * 0.35, width: r * 1.2, height: r * 0.8), transform: nil)
            fill(ctx, loop, red, from: CGPoint(x: c.x, y: c.y + r * 0.5), to: CGPoint(x: c.x, y: c.y - r * 0.5))
            ctx.setFillColor(rgb(0x3E0D0D, 0.55))
            ctx.fillEllipse(in: CGRect(x: c.x + sign * r * 0.55 - r * 0.22, y: c.y - r * 0.1, width: r * 0.44, height: r * 0.25))
        }
        ctx.setFillColor(rgb(0x8E2626))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.25, y: c.y - r * 0.28, width: r * 0.5, height: r * 0.56))
    }

    private func drawSnowflakeOrnament(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        hang(ctx, from: CGPoint(x: c.x, y: c.y + r * 1.05), r)
        ctx.setStrokeColor(rgb(0xFFFFFF, 0.95))
        ctx.setLineWidth(r * 0.13)
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3 + .pi / 2
            let e = CGPoint(x: c.x + cos(a) * r * 1.05, y: c.y + sin(a) * r * 1.05)
            ctx.move(to: c)
            ctx.addLine(to: e)
            let m = CGPoint(x: c.x + cos(a) * r * 0.6, y: c.y + sin(a) * r * 0.6)
            for s in [CGFloat(-0.7), 0.7] {
                ctx.move(to: m)
                ctx.addLine(to: CGPoint(x: m.x + cos(a + s) * r * 0.32, y: m.y + sin(a + s) * r * 0.32))
            }
        }
        ctx.strokePath()
        ctx.setFillColor(rgb(0xE6F1FB))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.18, y: c.y - r * 0.18, width: r * 0.36, height: r * 0.36))
    }

    private func drawWoodStar(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        hang(ctx, from: CGPoint(x: c.x, y: c.y + r * 1.05), r)
        let p = CGMutablePath()
        for i in 0..<10 {
            let rr = i % 2 == 0 ? r * 1.1 : r * 0.48
            let a = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
            let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        fill(ctx, p, [rgb(0xE2C595), rgb(0xB8925E)], from: CGPoint(x: c.x - r, y: c.y + r), to: CGPoint(x: c.x + r, y: c.y - r))
        ctx.addPath(p)
        ctx.setStrokeColor(rgb(0x8A6A3E))
        ctx.setLineWidth(r * 0.06)
        ctx.strokePath()
    }

    private func drawCatOrnament(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat) {
        hang(ctx, from: CGPoint(x: c.x, y: c.y + r * 1.15), r)
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r * 0.9, width: r * 2, height: r * 1.8))
        p.move(to: CGPoint(x: c.x - r * 0.85, y: c.y + r * 0.35))
        p.addLine(to: CGPoint(x: c.x - r * 0.7, y: c.y + r * 1.25))
        p.addLine(to: CGPoint(x: c.x - r * 0.2, y: c.y + r * 0.8))
        p.closeSubpath()
        p.move(to: CGPoint(x: c.x + r * 0.85, y: c.y + r * 0.35))
        p.addLine(to: CGPoint(x: c.x + r * 0.7, y: c.y + r * 1.25))
        p.addLine(to: CGPoint(x: c.x + r * 0.2, y: c.y + r * 0.8))
        p.closeSubpath()
        fill(ctx, p, [rgb(0x55544F), rgb(0x1E1E1C)], from: CGPoint(x: c.x - r * 0.5, y: c.y + r), to: CGPoint(x: c.x + r * 0.5, y: c.y - r))
        ctx.setFillColor(rgb(0xFAC775))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.5, y: c.y, width: r * 0.28, height: r * 0.32))
        ctx.fillEllipse(in: CGRect(x: c.x + r * 0.22, y: c.y, width: r * 0.28, height: r * 0.32))
        ctx.setFillColor(rgb(0xFFFFFF, 0.6))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.62, y: c.y + r * 0.35, width: r * 0.3, height: r * 0.18))
    }

    private func drawBauble(_ ctx: CGContext, center c: CGPoint, r rad: CGFloat, base: UInt32) {
        ctx.setStrokeColor(rgb(0xD9A441, 0.9))
        ctx.setLineWidth(rad * 0.06)
        ctx.move(to: CGPoint(x: c.x, y: c.y + rad))
        ctx.addLine(to: CGPoint(x: c.x + rad * 0.1, y: c.y + rad * 1.9))
        ctx.strokePath()

        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2))
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [mix(base, 0xFFFFFF, 0.55), rgb(base), mix(base, 0x000000, 0.55)] as CFArray,
                           locations: [0, 0.45, 1])!
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: c.x - rad * 0.35, y: c.y + rad * 0.35), startRadius: 0,
                               endCenter: c, endRadius: rad * 1.05, options: [])
        ctx.setFillColor(rgb(0xFFFFFF, 0.18))
        ctx.fillEllipse(in: CGRect(x: c.x - rad * 0.2, y: c.y - rad * 1.05, width: rad * 1.1, height: rad * 0.7))
        ctx.restoreGState()

        ctx.setFillColor(rgb(0xFFFFFF, 0.8))
        ctx.fillEllipse(in: CGRect(x: c.x - rad * 0.58, y: c.y + rad * 0.22, width: rad * 0.42, height: rad * 0.26))
        ctx.setFillColor(rgb(0xFFFFFF, 0.9))
        ctx.fillEllipse(in: CGRect(x: c.x - rad * 0.48, y: c.y + rad * 0.48, width: rad * 0.12, height: rad * 0.12))

        let cap = CGRect(x: c.x - rad * 0.24, y: c.y + rad * 0.86, width: rad * 0.48, height: rad * 0.3)
        ctx.saveGState()
        ctx.addRect(cap)
        ctx.clip()
        let cg = CGGradient(colorsSpace: nil, colors: [rgb(0x8A6420), rgb(0xF2D27A), rgb(0x8A6420)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(cg, start: CGPoint(x: cap.minX, y: 0), end: CGPoint(x: cap.maxX, y: 0), options: [])
        ctx.restoreGState()
    }

    private func drawGarland(_ ctx: CGContext) {
        for i in 0..<3 {
            let tStart = 0.7 - CGFloat(i) * 0.22
            let yL = baseY + tStart * treeH
            let yR = yL - treeH * 0.1
            let bead = treeH * 0.0065
            var x = cx - halfWidth(at: yL)
            let xEnd = cx + halfWidth(at: yR)
            while x < xEnd {
                let u = (x - (cx - halfWidth(at: yL))) / max(1, xEnd - (cx - halfWidth(at: yL)))
                let y = yL + (yR - yL) * u - sin(u * .pi) * treeH * 0.035
                if abs(x - cx) < halfWidth(at: y) * 0.93 {
                    ctx.setFillColor(rgb(0x9C7224))
                    ctx.fillEllipse(in: CGRect(x: x - bead, y: y - bead, width: bead * 2, height: bead * 2))
                    ctx.setFillColor(rgb(0xF6DC93))
                    ctx.fillEllipse(in: CGRect(x: x - bead * 0.55, y: y + bead * 0.05, width: bead * 0.8, height: bead * 0.8))
                }
                x += bead * 2.4
            }
        }
    }

    private func drawStar(_ ctx: CGContext) {
        starRadius = treeH * 0.062
        starCenter = CGPoint(x: cx, y: topY + starRadius * 0.25)
        let c = starCenter
        let g = CGGradient(colorsSpace: nil, colors: [rgb(0xFAC775, 0.45), rgb(0xFAC775, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: starRadius * 2.4, options: [])
        var pts: [CGPoint] = []
        for i in 0..<10 {
            let rr = i % 2 == 0 ? starRadius : starRadius * 0.42
            let a = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
            pts.append(CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr))
        }
        for i in 0..<10 {
            ctx.move(to: c)
            ctx.addLine(to: pts[i])
            ctx.addLine(to: pts[(i + 1) % 10])
            ctx.closePath()
            ctx.setFillColor(i % 2 == 0 ? rgb(0xFFE08A) : rgb(0xD39A2C))
            ctx.fillPath()
        }
        ctx.addLines(between: pts + [pts[0]])
        ctx.setStrokeColor(rgb(0x9C6B1A))
        ctx.setLineWidth(starRadius * 0.04)
        ctx.strokePath()
    }

    private func drawSnowMound(_ ctx: CGContext) {
        let y = baseY - treeH * 0.045
        var blobs: [CGRect] = []
        for i in 0..<9 {
            let u = CGFloat(i) / 8 - 0.5
            let w = maxHalf * r(0.45...0.7)
            let h = treeH * r(0.045...0.075) * (1 - abs(u) * 0.8)
            blobs.append(CGRect(x: cx + u * maxHalf * 1.7 - w / 2, y: y - h * 0.5, width: w, height: h))
        }
        ctx.setFillColor(rgb(0xBFD3E8))
        for b in blobs { ctx.fillEllipse(in: b.offsetBy(dx: 0, dy: -treeH * 0.006)) }
        ctx.setFillColor(rgb(0xF4F8FC))
        for b in blobs { ctx.fillEllipse(in: b) }
        ctx.setFillColor(rgb(0xFFFFFF))
        for b in blobs { ctx.fillEllipse(in: b.insetBy(dx: b.width * 0.15, dy: b.height * 0.2).offsetBy(dx: 0, dy: b.height * 0.12)) }
    }

    private func drawGifts(_ ctx: CGContext) {
        let u = treeH
        let ground = baseY - u * 0.07
        drawGift(ctx, CGRect(x: cx + maxHalf * 0.3, y: ground - u * 0.04, width: u * 0.13, height: u * 0.1), body: 0x0F4A37, ribbon: 0xE5B55A)
    }

    private func drawGift(_ ctx: CGContext, _ box: CGRect, body: UInt32, ribbon: UInt32) {
        ctx.saveGState()
        ctx.addRect(box)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [mix(body, 0xFFFFFF, 0.12), rgb(body), mix(body, 0x000000, 0.3)] as CFArray,
                           locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: box.minX, y: box.maxY), end: CGPoint(x: box.maxX, y: box.minY), options: [])
        ctx.restoreGState()

        let lid = CGRect(x: box.minX - box.width * 0.04, y: box.maxY - box.height * 0.2, width: box.width * 1.08, height: box.height * 0.22)
        ctx.setFillColor(mix(body, 0x000000, 0.12))
        ctx.fill(lid)
        ctx.setFillColor(mix(body, 0xFFFFFF, 0.18))
        ctx.fill(CGRect(x: lid.minX, y: lid.maxY - lid.height * 0.25, width: lid.width, height: lid.height * 0.25))

        let rw = box.width * 0.14
        let stripe = CGRect(x: box.midX - rw / 2, y: box.minY, width: rw, height: lid.maxY - box.minY)
        ctx.saveGState()
        ctx.addRect(stripe)
        ctx.clip()
        let rg = CGGradient(colorsSpace: nil, colors: [mix(ribbon, 0x000000, 0.25), mix(ribbon, 0xFFFFFF, 0.35), mix(ribbon, 0x000000, 0.25)] as CFArray,
                            locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(rg, start: CGPoint(x: stripe.minX, y: 0), end: CGPoint(x: stripe.maxX, y: 0), options: [])
        ctx.restoreGState()

        let k = CGPoint(x: box.midX, y: lid.maxY + rw * 0.1)
        for sign in [CGFloat(-1), 1] {
            ctx.saveGState()
            ctx.translateBy(x: k.x + sign * rw * 0.9, y: k.y + rw * 0.45)
            ctx.rotate(by: sign * 0.45)
            ctx.setFillColor(rgb(ribbon))
            ctx.fillEllipse(in: CGRect(x: -rw * 1.05, y: -rw * 0.5, width: rw * 2.1, height: rw * 1.0))
            ctx.setFillColor(mix(ribbon, 0x000000, 0.35))
            ctx.fillEllipse(in: CGRect(x: -rw * 0.55, y: -rw * 0.22, width: rw * 1.1, height: rw * 0.44))
            ctx.restoreGState()
        }
        ctx.setFillColor(mix(ribbon, 0x000000, 0.15))
        ctx.fillEllipse(in: CGRect(x: k.x - rw * 0.4, y: k.y, width: rw * 0.8, height: rw * 0.7))

        ctx.setFillColor(rgb(0xFFFFFF, 0.95))
        ctx.fillEllipse(in: CGRect(x: lid.minX, y: lid.maxY - lid.height * 0.35, width: lid.width * 0.42, height: lid.height * 0.7))
    }

    private func drawCushion(_ ctx: CGContext) {
        let c = CGPoint(x: catFrame.midX, y: catFrame.minY + catFrame.height * 0.06)
        let rx = catFrame.width * 0.52, ry = catFrame.width * 0.115
        let sideH = catFrame.width * 0.085
        // Shadow on the snow.
        ctx.setFillColor(rgb(0x0C447C, 0.25))
        ctx.fillEllipse(in: CGRect(x: c.x - rx * 1.05, y: c.y - sideH - ry * 1.1, width: rx * 2.1, height: ry * 1.6))
        // Side band.
        let side = CGMutablePath()
        side.addEllipse(in: CGRect(x: c.x - rx, y: c.y - sideH - ry, width: rx * 2, height: ry * 2))
        side.addRect(CGRect(x: c.x - rx, y: c.y - sideH, width: rx * 2, height: sideH))
        ctx.saveGState()
        ctx.addPath(side)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [rgb(0x5A1414), rgb(0x8E2626), rgb(0x5A1414)] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: c.x - rx, y: 0), end: CGPoint(x: c.x + rx, y: 0), options: [])
        for k in 1..<6 {
            let x = c.x - rx + CGFloat(k) * rx / 3
            ctx.setStrokeColor(rgb(0x3E0D0D, 0.45))
            ctx.setLineWidth(rx * 0.012)
            ctx.move(to: CGPoint(x: x, y: c.y - sideH - ry * 0.9))
            ctx.addQuadCurve(to: CGPoint(x: x, y: c.y), control: CGPoint(x: x + (x - c.x) * 0.08, y: c.y - sideH * 0.5))
            ctx.strokePath()
        }
        ctx.restoreGState()
        // Velvet top.
        let top = CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2)
        ctx.saveGState()
        ctx.addEllipse(in: top)
        ctx.clip()
        let tg = CGGradient(colorsSpace: nil, colors: [rgb(0xC9504B), rgb(0xA32D2D), rgb(0x7A1E1E)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawRadialGradient(tg, startCenter: CGPoint(x: c.x + rx * 0.3, y: c.y + ry * 0.4), startRadius: 0, endCenter: c, endRadius: rx * 1.1, options: [])
        ctx.restoreGState()
        // Gold piping and tufting button.
        ctx.setStrokeColor(rgb(0xD9A441))
        ctx.setLineWidth(rx * 0.022)
        ctx.strokeEllipse(in: top.insetBy(dx: rx * 0.01, dy: ry * 0.04))
        ctx.setFillColor(rgb(0x5A1414))
        ctx.fillEllipse(in: CGRect(x: c.x - rx * 0.03, y: c.y - ry * 0.12, width: rx * 0.06, height: ry * 0.24))
    }

    private func drawMug(_ ctx: CGContext) {
        let w = size.width * 0.042, h = size.width * 0.05
        let body = CGRect(x: mugTop.x - w / 2, y: mugTop.y - h, width: w, height: h)
        ctx.setFillColor(rgb(0x0C447C, 0.22))
        ctx.fillEllipse(in: CGRect(x: body.minX - w * 0.15, y: body.minY - w * 0.12, width: w * 1.5, height: w * 0.3))
        ctx.setStrokeColor(rgb(0xE9DCC4))
        ctx.setLineWidth(w * 0.11)
        ctx.strokeEllipse(in: CGRect(x: body.maxX - w * 0.12, y: body.minY + h * 0.28, width: w * 0.42, height: h * 0.45))
        let path = CGMutablePath()
        path.addRoundedRect(in: body, cornerWidth: w * 0.18, cornerHeight: w * 0.18)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [rgb(0xC9BBA0), rgb(0xFAF3E6), rgb(0xB8A88C)] as CFArray, locations: [0, 0.4, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: body.minX, y: 0), end: CGPoint(x: body.maxX, y: 0), options: [])
        ctx.setFillColor(rgb(0xA32D2D))
        ctx.fill(CGRect(x: body.minX, y: body.minY + h * 0.42, width: w, height: h * 0.1))
        ctx.restoreGState()
        let rim = CGRect(x: body.minX, y: body.maxY - w * 0.14, width: w, height: w * 0.28)
        ctx.setFillColor(rgb(0xEFE6D4))
        ctx.fillEllipse(in: rim)
        ctx.setFillColor(rgb(0x5A3A22))
        ctx.fillEllipse(in: rim.insetBy(dx: w * 0.08, dy: w * 0.04))
        ctx.setFillColor(rgb(0xFFFFFF))
        ctx.fill(CGRect(x: mugTop.x - w * 0.18, y: rim.midY - w * 0.04, width: w * 0.14, height: w * 0.1))
        ctx.fill(CGRect(x: mugTop.x + w * 0.04, y: rim.midY - w * 0.01, width: w * 0.12, height: w * 0.09))
    }

    var treeCenterX: CGFloat { cx }
    var treeBase: CGFloat { baseY }
    var treeHeight: CGFloat { treeH }
    func treeHalfWidth(at y: CGFloat) -> CGFloat { halfWidth(at: y) }

    /// A spot inside the tree (scene coordinates) for a newly collected ornament, away from the others.
    func freeSpot(avoiding taken: [CGPoint]) -> CGPoint {
        var best = CGPoint(x: cx, y: baseY + treeH * 0.4)
        var bestScore: CGFloat = -1
        for _ in 0..<60 {
            let t = CGFloat.random(in: 0.12...0.78)
            let y = baseY + t * treeH
            let hw = halfWidth(at: y) * 0.75
            let p = CGPoint(x: cx + CGFloat.random(in: -hw...hw), y: y)
            let others = taken + ornaments.map(\.0)
            let score = others.map { hypot($0.x - p.x, $0.y - p.y) }.min() ?? 1000
            if score > bestScore { best = p; bestScore = score }
        }
        return best
    }

    private func sampleLights() {
        var tries = 0
        while lights.count < 18, tries < 4000 {
            tries += 1
            let t = r(0.04...0.92)
            let y = baseY + t * treeH
            let hw = halfWidth(at: y) * 0.88
            let x = cx + r(-hw...hw)
            if lights.contains(where: { hypot($0.x - x, $0.y - y) < treeH * 0.08 }) { continue }
            lights.append(CGPoint(x: x, y: y))
        }
    }
}
