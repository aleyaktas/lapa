import AppKit
import CoreGraphics

/// Santa's sleigh and a galloping reindeer (two leg poses), facing right. Style B: wine sleigh, gold trim, dark-brown reindeer.
enum SleighArt {
    static let sleighAspect: CGFloat = 0.7
    static let deerAspect: CGFloat = 0.85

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

    private static func gradientFill(_ ctx: CGContext, _ path: CGPath, _ colors: [CGColor], _ a: CGPoint, _ b: CGPoint) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    static func sleigh(width w: CGFloat, scale: CGFloat) -> CGImage {
        let ctx = context(CGSize(width: w, height: w * sleighAspect), scale)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * w) }

        // Sack of presents behind Santa.
        let sack = CGMutablePath()
        sack.addEllipse(in: CGRect(origin: P(0.08, 0.26), size: CGSize(width: 0.3 * w, height: 0.26 * w)))
        gradientFill(ctx, sack, [rgb(0x8A5A2B), rgb(0x5C3A1A)], P(0.1, 0.5), P(0.35, 0.26))
        for (x, y, c) in [(0.13, 0.47, 0x0F4A37), (0.22, 0.5, 0xD9A441), (0.29, 0.46, 0xEDE3CF)] as [(CGFloat, CGFloat, UInt32)] {
            ctx.setFillColor(rgb(c))
            ctx.fill(CGRect(origin: P(x, y), size: CGSize(width: 0.07 * w, height: 0.07 * w)))
            ctx.setFillColor(rgb(0xA32D2D))
            ctx.fill(CGRect(origin: P(x + 0.03, y), size: CGSize(width: 0.012 * w, height: 0.07 * w)))
        }

        // Santa.
        gradientFill(ctx, CGPath(ellipseIn: CGRect(origin: P(0.36, 0.25), size: CGSize(width: 0.24 * w, height: 0.26 * w)), transform: nil),
                     [rgb(0xD9534F), rgb(0x8E2626)], P(0.4, 0.5), P(0.58, 0.26))
        ctx.setStrokeColor(rgb(0x8E2626))
        ctx.setLineWidth(0.05 * w)
        ctx.move(to: P(0.54, 0.4))
        ctx.addLine(to: P(0.68, 0.36))
        ctx.strokePath()
        ctx.setFillColor(rgb(0xF4F1EA))
        ctx.fillEllipse(in: CGRect(origin: P(0.665, 0.335), size: CGSize(width: 0.045 * w, height: 0.045 * w)))
        ctx.setFillColor(rgb(0xF2C9A8))
        ctx.fillEllipse(in: CGRect(origin: P(0.43, 0.5), size: CGSize(width: 0.12 * w, height: 0.12 * w)))
        let beard = CGMutablePath()
        beard.move(to: P(0.46, 0.55))
        beard.addQuadCurve(to: P(0.56, 0.42), control: P(0.47, 0.42))
        beard.addQuadCurve(to: P(0.57, 0.56), control: P(0.6, 0.48))
        beard.closeSubpath()
        ctx.addPath(beard)
        ctx.setFillColor(rgb(0xFAFAF7))
        ctx.fillPath()
        let hat = CGMutablePath()
        hat.move(to: P(0.42, 0.6))
        hat.addQuadCurve(to: P(0.32, 0.66), control: P(0.42, 0.72))
        hat.addLine(to: P(0.56, 0.6))
        hat.closeSubpath()
        ctx.addPath(hat)
        ctx.setFillColor(rgb(0xB83A36))
        ctx.fillPath()
        ctx.setFillColor(rgb(0xFAFAF7))
        ctx.fill(CGRect(origin: P(0.41, 0.585), size: CGSize(width: 0.16 * w, height: 0.03 * w)))
        ctx.fillEllipse(in: CGRect(origin: P(0.29, 0.63), size: CGSize(width: 0.05 * w, height: 0.05 * w)))

        // Sleigh body: tall curled back, low front scroll.
        let body = CGMutablePath()
        body.move(to: P(0.06, 0.14))
        body.addLine(to: P(0.02, 0.4))
        body.addQuadCurve(to: P(0.12, 0.44), control: P(0.03, 0.5))
        body.addQuadCurve(to: P(0.3, 0.34), control: P(0.2, 0.36))
        body.addLine(to: P(0.66, 0.32))
        body.addQuadCurve(to: P(0.84, 0.36), control: P(0.76, 0.3))
        body.addQuadCurve(to: P(0.8, 0.18), control: P(0.9, 0.26))
        body.addQuadCurve(to: P(0.06, 0.14), control: P(0.45, 0.1))
        body.closeSubpath()
        gradientFill(ctx, body, [rgb(0xC9504B), rgb(0xA32D2D), rgb(0x6E1A1A)], P(0.4, 0.4), P(0.4, 0.12))
        ctx.addPath(body)
        ctx.setStrokeColor(rgb(0xE5B55A))
        ctx.setLineWidth(0.014 * w)
        ctx.strokePath()
        ctx.setStrokeColor(rgb(0xE5B55A, 0.8))
        ctx.setLineWidth(0.008 * w)
        ctx.move(to: P(0.2, 0.25))
        ctx.addQuadCurve(to: P(0.62, 0.24), control: P(0.4, 0.18))
        ctx.strokePath()

        // Runner with a curl at the front.
        ctx.setStrokeColor(rgb(0xD9A441))
        ctx.setLineWidth(0.02 * w)
        for x in [0.18, 0.42, 0.66] as [CGFloat] {
            ctx.move(to: P(x, 0.15))
            ctx.addLine(to: P(x - 0.02, 0.05))
        }
        ctx.strokePath()
        ctx.setLineWidth(0.026 * w)
        ctx.move(to: P(0.0, 0.07))
        ctx.addQuadCurve(to: P(0.04, 0.04), control: P(0.0, 0.035))
        ctx.addLine(to: P(0.86, 0.04))
        ctx.addQuadCurve(to: P(0.97, 0.13), control: P(0.98, 0.04))
        ctx.addQuadCurve(to: P(0.92, 0.12), control: P(0.95, 0.17))
        ctx.strokePath()
        return ctx.makeImage()!
    }

    /// pose 0 = legs stretched (leap), pose 1 = legs gathered.
    static func reindeer(width w: CGFloat, scale: CGFloat, pose: Int, redNose: Bool) -> CGImage {
        let ctx = context(CGSize(width: w, height: w * deerAspect), scale)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * w) }
        let fur = [rgb(0x9A6534), rgb(0x6B4423), rgb(0x46290F)]

        // Legs (behind the body).
        ctx.setStrokeColor(rgb(0x4A2E14))
        ctx.setLineWidth(0.045 * w)
        let legs: [(CGPoint, CGPoint, CGPoint)] = pose == 0
            ? [(P(0.66, 0.36), P(0.8, 0.26), P(0.92, 0.22)), (P(0.6, 0.36), P(0.72, 0.24), P(0.82, 0.18)),
               (P(0.3, 0.38), P(0.18, 0.28), P(0.05, 0.27)), (P(0.24, 0.38), P(0.14, 0.24), P(0.02, 0.2))]
            : [(P(0.66, 0.36), P(0.7, 0.22), P(0.6, 0.16)), (P(0.6, 0.36), P(0.62, 0.22), P(0.54, 0.17)),
               (P(0.3, 0.38), P(0.34, 0.24), P(0.42, 0.18)), (P(0.24, 0.38), P(0.28, 0.22), P(0.36, 0.17))]
        for (i, leg) in legs.enumerated() {
            ctx.setStrokeColor(i % 2 == 0 ? rgb(0x5A3818) : rgb(0x3E2410))
            ctx.move(to: leg.0)
            ctx.addLine(to: leg.1)
            ctx.addLine(to: leg.2)
            ctx.strokePath()
            ctx.setFillColor(rgb(0x2A1A0C))
            ctx.fillEllipse(in: CGRect(x: leg.2.x - 0.022 * w, y: leg.2.y - 0.018 * w, width: 0.044 * w, height: 0.034 * w))
        }

        // Body, neck, head.
        let body = CGMutablePath()
        body.addEllipse(in: CGRect(origin: P(0.16, 0.3), size: CGSize(width: 0.58 * w, height: 0.24 * w)))
        let neck = CGMutablePath()
        neck.move(to: P(0.62, 0.48))
        neck.addQuadCurve(to: P(0.78, 0.7), control: P(0.66, 0.64))
        neck.addLine(to: P(0.86, 0.64))
        neck.addQuadCurve(to: P(0.72, 0.4), control: P(0.76, 0.48))
        neck.closeSubpath()
        body.addPath(neck)
        body.addEllipse(in: CGRect(origin: P(0.76, 0.61), size: CGSize(width: 0.17 * w, height: 0.11 * w)))
        let snout = CGMutablePath()
        snout.move(to: P(0.88, 0.69))
        snout.addQuadCurve(to: P(0.99, 0.64), control: P(0.97, 0.7))
        snout.addQuadCurve(to: P(0.87, 0.62), control: P(0.95, 0.6))
        snout.closeSubpath()
        body.addPath(snout)
        gradientFill(ctx, body, fur, P(0.5, 0.75), P(0.5, 0.3))
        ctx.setFillColor(rgb(0xEDE3CF, 0.85))
        ctx.fillEllipse(in: CGRect(origin: P(0.3, 0.31), size: CGSize(width: 0.32 * w, height: 0.08 * w)))
        ctx.fillEllipse(in: CGRect(origin: P(0.1, 0.46), size: CGSize(width: 0.09 * w, height: 0.07 * w)))

        // Ear, eye, nose.
        ctx.setFillColor(rgb(0x6B4423))
        ctx.fillEllipse(in: CGRect(origin: P(0.74, 0.7), size: CGSize(width: 0.08 * w, height: 0.04 * w)))
        ctx.setFillColor(rgb(0x1A120A))
        ctx.fillEllipse(in: CGRect(origin: P(0.86, 0.68), size: CGSize(width: 0.022 * w, height: 0.022 * w)))
        ctx.setFillColor(redNose ? rgb(0xE24B4A) : rgb(0x2A1A0C))
        ctx.fillEllipse(in: CGRect(origin: P(0.965, 0.635), size: CGSize(width: 0.035 * w, height: 0.035 * w)))

        // Antlers.
        ctx.setStrokeColor(rgb(0xD8BE8F))
        ctx.setLineWidth(0.022 * w)
        ctx.move(to: P(0.8, 0.72)); ctx.addQuadCurve(to: P(0.7, 0.92), control: P(0.72, 0.8))
        ctx.move(to: P(0.73, 0.83)); ctx.addLine(to: P(0.66, 0.86))
        ctx.move(to: P(0.71, 0.89)); ctx.addLine(to: P(0.66, 0.96))
        ctx.move(to: P(0.84, 0.72)); ctx.addQuadCurve(to: P(0.8, 0.95), control: P(0.86, 0.84))
        ctx.move(to: P(0.83, 0.86)); ctx.addLine(to: P(0.9, 0.9))
        ctx.strokePath()

        // Harness with a bell.
        ctx.setStrokeColor(rgb(0xA32D2D))
        ctx.setLineWidth(0.035 * w)
        ctx.move(to: P(0.64, 0.5)); ctx.addLine(to: P(0.72, 0.42))
        ctx.move(to: P(0.42, 0.54)); ctx.addLine(to: P(0.42, 0.3))
        ctx.strokePath()
        ctx.setFillColor(rgb(0xE5B55A))
        ctx.fillEllipse(in: CGRect(origin: P(0.66, 0.4), size: CGSize(width: 0.05 * w, height: 0.05 * w)))
        return ctx.makeImage()!
    }
}
