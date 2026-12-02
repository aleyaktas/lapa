import AppKit
import CoreGraphics

/// A curled-up sleeping cat, painted in pieces so the head can lift and the tail tip can flick.
/// Coordinates are in "cat units": x 0...1 across the cat's width, y 0...0.62 upward.
enum CatArt {
    static let aspect: CGFloat = 0.62
    /// Where the tail tip attaches, in cat units.
    static let tailPivot = CGPoint(x: 0.53, y: 0.07)
    static let tipSize = CGSize(width: 0.2, height: 0.12)
    /// The head image covers this rectangle (cat units); it pivots at the neck.
    static let headRect = CGRect(x: 0.6, y: 0.08, width: 0.4, height: 0.42)
    static let neck = CGPoint(x: 0.69, y: 0.19)

    private static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }

    private static func context(_ size: CGSize, _ scale: CGFloat) -> CGContext {
        let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: scale, y: scale)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        return ctx
    }

    private static func furGradient() -> CGGradient {
        CGGradient(colorsSpace: nil, colors: [rgb(0x55544F), rgb(0x3A3936), rgb(0x1E1E1C)] as CFArray, locations: [0, 0.45, 1])!
    }

    private static func warmGlow() -> CGGradient {
        CGGradient(colorsSpace: nil, colors: [rgb(0xFAC775, 0.32), rgb(0xFAC775, 0)] as CFArray, locations: [0, 1])!
    }

    /// Body and the wrapped part of the tail (no head).
    static func body(width cw: CGFloat, scale: CGFloat) -> CGImage {
        let size = CGSize(width: cw, height: cw * aspect)
        let ctx = context(size, scale)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * cw, y: y * cw) }
        func E(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGRect {
            CGRect(x: (x - rx) * cw, y: (y - ry) * cw, width: rx * 2 * cw, height: ry * 2 * cw)
        }

        let silhouette = CGMutablePath()
        silhouette.addEllipse(in: E(0.45, 0.24, 0.34, 0.2))
        silhouette.addEllipse(in: E(0.3, 0.29, 0.22, 0.2))
        silhouette.addEllipse(in: E(0.65, 0.19, 0.16, 0.13))

        ctx.setFillColor(rgb(0x3E0D0D, 0.45))
        ctx.fillEllipse(in: E(0.48, 0.05, 0.4, 0.05))

        ctx.saveGState()
        ctx.addPath(silhouette)
        ctx.clip(using: .winding)
        ctx.drawLinearGradient(furGradient(), start: P(0.4, 0.5), end: P(0.5, 0.02), options: [])
        ctx.drawRadialGradient(warmGlow(), startCenter: P(1.05, 0.42), startRadius: 0, endCenter: P(1.05, 0.42), endRadius: cw * 0.55, options: [])
        ctx.setStrokeColor(rgb(0x6A6964, 0.35))
        ctx.setLineWidth(cw * 0.004)
        for i in 0..<26 {
            let a = CGFloat(i) / 25
            let x = 0.14 + a * 0.6
            let y = 0.3 + sin(a * .pi) * 0.12
            ctx.move(to: P(x, y))
            ctx.addLine(to: P(x + 0.025, y - 0.012))
        }
        ctx.strokePath()
        ctx.restoreGState()

        ctx.setStrokeColor(rgb(0x2A2A27))
        ctx.setLineWidth(cw * 0.075)
        ctx.move(to: P(0.12, 0.2))
        ctx.addQuadCurve(to: P(0.32, 0.055), control: P(0.06, 0.04))
        ctx.addQuadCurve(to: P(tailPivot.x, tailPivot.y), control: P(0.43, 0.05))
        ctx.strokePath()
        ctx.setStrokeColor(rgb(0x4A4945, 0.6))
        ctx.setLineWidth(cw * 0.012)
        ctx.move(to: P(0.14, 0.215))
        ctx.addQuadCurve(to: P(0.33, 0.08), control: P(0.08, 0.07))
        ctx.strokePath()

        ctx.setFillColor(rgb(0x2E2E2B))
        ctx.fillEllipse(in: E(0.66, 0.075, 0.06, 0.03))
        return ctx.makeImage()!
    }

    /// The head with ears and face. Drawn in cat units, cropped to `headRect`.
    static func head(width cw: CGFloat, scale: CGFloat, eyesOpen: Bool) -> CGImage {
        let size = CGSize(width: headRect.width * cw, height: headRect.height * cw)
        let ctx = context(size, scale)
        ctx.translateBy(x: -headRect.minX * cw, y: -headRect.minY * cw)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * cw, y: y * cw) }
        func E(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGRect {
            CGRect(x: (x - rx) * cw, y: (y - ry) * cw, width: rx * 2 * cw, height: ry * 2 * cw)
        }

        let shape = CGMutablePath()
        shape.addEllipse(in: E(0.78, 0.25, 0.145, 0.125))
        shape.move(to: P(0.67, 0.31)); shape.addLine(to: P(0.69, 0.45)); shape.addLine(to: P(0.76, 0.36)); shape.closeSubpath()
        shape.move(to: P(0.8, 0.36)); shape.addLine(to: P(0.88, 0.44)); shape.addLine(to: P(0.9, 0.31)); shape.closeSubpath()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip(using: .winding)
        ctx.drawLinearGradient(furGradient(), start: P(0.78, 0.46), end: P(0.78, 0.1), options: [])
        ctx.drawRadialGradient(warmGlow(), startCenter: P(1.05, 0.42), startRadius: 0, endCenter: P(1.05, 0.42), endRadius: cw * 0.55, options: [])
        ctx.restoreGState()

        ctx.setFillColor(rgb(0x8A3A4A, 0.55))
        for tri in [[P(0.69, 0.33), P(0.7, 0.42), P(0.745, 0.355)], [P(0.82, 0.355), P(0.875, 0.415), P(0.885, 0.33)]] {
            ctx.addLines(between: tri)
            ctx.closePath()
            ctx.fillPath()
        }

        for (x, y) in [(0.745, 0.27), (0.835, 0.265)] as [(CGFloat, CGFloat)] {
            if eyesOpen {
                let eye = CGMutablePath()
                eye.move(to: P(x - 0.03, y))
                eye.addQuadCurve(to: P(x + 0.03, y), control: P(x, y + 0.03))
                eye.addQuadCurve(to: P(x - 0.03, y), control: P(x, y - 0.03))
                ctx.addPath(eye)
                ctx.setFillColor(rgb(0xF2C14E))
                ctx.fillPath()
                ctx.setFillColor(rgb(0x1A1A18))
                ctx.fillEllipse(in: E(x + 0.004, y, 0.007, 0.014))
                ctx.setFillColor(rgb(0xFFFFFF, 0.85))
                ctx.fillEllipse(in: E(x - 0.008, y + 0.007, 0.004, 0.004))
            } else {
                ctx.setStrokeColor(rgb(0xB4B2A9, 0.85))
                ctx.setLineWidth(cw * 0.007)
                ctx.move(to: P(x - 0.026, y + 0.004))
                ctx.addQuadCurve(to: P(x + 0.026, y + 0.004), control: P(x, y - 0.014))
                ctx.strokePath()
            }
        }
        ctx.setFillColor(rgb(0xC9738A, 0.85))
        ctx.addLines(between: [P(0.79, 0.232), P(0.805, 0.232), P(0.7975, 0.222)])
        ctx.closePath()
        ctx.fillPath()
        ctx.setStrokeColor(rgb(0xD3D1C7, 0.4))
        ctx.setLineWidth(cw * 0.003)
        for (dy, len) in [(0.0, 0.1), (-0.012, 0.09), (0.012, 0.085)] as [(CGFloat, CGFloat)] {
            ctx.move(to: P(0.83, 0.225 + dy))
            ctx.addLine(to: P(min(0.99, 0.83 + len), 0.225 + dy * 2.2))
        }
        ctx.strokePath()
        return ctx.makeImage()!
    }

    /// The flicking tail tip; its left-middle is the pivot.
    static func tailTip(width cw: CGFloat, scale: CGFloat) -> CGImage {
        let size = CGSize(width: tipSize.width * cw, height: tipSize.height * cw)
        let ctx = context(size, scale)
        let mid = size.height / 2
        ctx.setStrokeColor(rgb(0x2A2A27))
        ctx.setLineWidth(cw * 0.07)
        ctx.move(to: CGPoint(x: cw * 0.01, y: mid))
        ctx.addQuadCurve(to: CGPoint(x: cw * 0.15, y: mid + cw * 0.025), control: CGPoint(x: cw * 0.09, y: mid - cw * 0.012))
        ctx.strokePath()
        ctx.setStrokeColor(rgb(0x4A4945, 0.6))
        ctx.setLineWidth(cw * 0.012)
        ctx.move(to: CGPoint(x: cw * 0.02, y: mid + cw * 0.02))
        ctx.addQuadCurve(to: CGPoint(x: cw * 0.14, y: mid + cw * 0.04), control: CGPoint(x: cw * 0.09, y: mid + cw * 0.012))
        ctx.strokePath()
        return ctx.makeImage()!
    }

    // MARK: Standing cat (facing right) — width w, height 0.82w. pose 0/1 = walk steps, 2 = paw raised.
    static let standAspect: CGFloat = 0.82

    static func standing(width w: CGFloat, scale: CGFloat, pose: Int) -> CGImage {
        let size = CGSize(width: w, height: w * standAspect)
        let ctx = context(size, scale)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * w) }
        func E(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGRect {
            CGRect(x: (x - rx) * w, y: (y - ry) * w, width: rx * 2 * w, height: ry * 2 * w)
        }
        func leg(_ hip: CGPoint, _ foot: CGPoint, _ c: CGColor) {
            ctx.setStrokeColor(c)
            ctx.setLineWidth(0.085 * w)
            ctx.move(to: hip)
            ctx.addLine(to: foot)
            ctx.strokePath()
            ctx.setFillColor(c)
            ctx.fillEllipse(in: CGRect(x: foot.x - 0.04 * w, y: foot.y - 0.02 * w, width: 0.08 * w, height: 0.04 * w))
        }
        let far = rgb(0x2A2A27), near = rgb(0x3A3936)
        // Far legs first.
        let step: CGFloat = pose == 0 ? 0.06 : -0.06
        if pose == 2 {
            leg(P(0.7, 0.36), P(0.71, 0.04), far)
            leg(P(0.26, 0.36), P(0.22, 0.04), far)
        } else {
            leg(P(0.7, 0.36), P(0.7 - step, 0.04), far)
            leg(P(0.26, 0.36), P(0.26 + step, 0.04), far)
        }
        // Tail curling up.
        ctx.setStrokeColor(rgb(0x2E2E2B))
        ctx.setLineWidth(0.06 * w)
        ctx.move(to: P(0.17, 0.42))
        ctx.addCurve(to: P(0.06, 0.74), control1: P(0.04, 0.44), control2: P(0.02, 0.62))
        ctx.addQuadCurve(to: P(0.13, 0.78), control: P(0.08, 0.82))
        ctx.strokePath()

        let shape = CGMutablePath()
        shape.addEllipse(in: E(0.45, 0.41, 0.31, 0.15))
        shape.addEllipse(in: E(0.71, 0.5, 0.1, 0.12))
        shape.addEllipse(in: E(0.82, 0.6, 0.115, 0.1))
        shape.move(to: P(0.74, 0.65)); shape.addLine(to: P(0.76, 0.78)); shape.addLine(to: P(0.82, 0.68)); shape.closeSubpath()
        shape.move(to: P(0.85, 0.68)); shape.addLine(to: P(0.91, 0.78)); shape.addLine(to: P(0.93, 0.63)); shape.closeSubpath()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip(using: .winding)
        ctx.drawLinearGradient(furGradient(), start: P(0.5, 0.75), end: P(0.5, 0.28), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.drawRadialGradient(warmGlow(), startCenter: P(1.1, 0.6), startRadius: 0, endCenter: P(1.1, 0.6), endRadius: w * 0.6, options: [])
        ctx.restoreGState()
        ctx.setFillColor(rgb(0x8A3A4A, 0.55))
        ctx.addLines(between: [P(0.755, 0.67), P(0.765, 0.75), P(0.8, 0.69)]); ctx.closePath(); ctx.fillPath()
        ctx.addLines(between: [P(0.87, 0.69), P(0.905, 0.75), P(0.915, 0.66)]); ctx.closePath(); ctx.fillPath()
        // Eye, nose, whiskers.
        let eye = CGMutablePath()
        eye.move(to: P(0.835, 0.625)); eye.addQuadCurve(to: P(0.885, 0.625), control: P(0.86, 0.65))
        eye.addQuadCurve(to: P(0.835, 0.625), control: P(0.86, 0.6)); ctx.addPath(eye)
        ctx.setFillColor(rgb(0xF2C14E)); ctx.fillPath()
        ctx.setFillColor(rgb(0x1A1A18)); ctx.fillEllipse(in: E(0.864, 0.625, 0.006, 0.012))
        ctx.setFillColor(rgb(0xC9738A)); ctx.fillEllipse(in: E(0.93, 0.585, 0.012, 0.009))
        ctx.setStrokeColor(rgb(0xD3D1C7, 0.45)); ctx.setLineWidth(w * 0.004)
        for dy in [0.0, 0.015] as [CGFloat] { ctx.move(to: P(0.92, 0.575 - dy)); ctx.addLine(to: P(0.99, 0.585 - dy * 2)) }
        ctx.strokePath()

        // Near legs on top.
        if pose == 2 {
            leg(P(0.74, 0.42), P(0.99, 0.5), near) // paw up, batting
            leg(P(0.32, 0.36), P(0.32, 0.04), near)
        } else {
            leg(P(0.74, 0.38), P(0.74 + step, 0.04), near)
            leg(P(0.32, 0.36), P(0.32 - step, 0.04), near)
        }
        return ctx.makeImage()!
    }
}
