import AppKit
import SpriteKit

/// A present Santa drops. Painted as a box and a separate lid so it can pop open.
enum GiftArt {
    struct Look { let body: UInt32; let ribbon: UInt32 }
    static let looks = [Look(body: 0xA32D2D, ribbon: 0xE5B55A), Look(body: 0x0F4A37, ribbon: 0xE5B55A),
                        Look(body: 0xEDE3CF, ribbon: 0xA32D2D), Look(body: 0xD9A441, ribbon: 0x7A1E2B)]

    private static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }
    private static func shade(_ hex: UInt32, _ f: CGFloat) -> CGColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255, g = CGFloat((hex >> 8) & 0xFF) / 255, b = CGFloat(hex & 0xFF) / 255
        let t: CGFloat = f > 0 ? 1 : 0, k = abs(f)
        return CGColor(srgbRed: r + (t - r) * k, green: g + (t - g) * k, blue: b + (t - b) * k, alpha: 1)
    }
    private static func context(_ size: CGSize, _ scale: CGFloat) -> CGContext {
        let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: scale, y: scale)
        return ctx
    }

    /// Box without lid; size w × 0.8w.
    static func box(_ look: Look, width w: CGFloat, scale: CGFloat) -> CGImage {
        let size = CGSize(width: w, height: w * 0.8)
        let ctx = context(size, scale)
        let rect = CGRect(x: w * 0.06, y: 0, width: w * 0.88, height: w * 0.78)
        ctx.saveGState()
        ctx.addRect(rect)
        ctx.clip()
        let g = CGGradient(colorsSpace: nil, colors: [shade(look.body, 0.15), rgb(look.body), shade(look.body, -0.35)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
        ctx.restoreGState()
        let rw = w * 0.13
        let stripe = CGRect(x: w / 2 - rw / 2, y: 0, width: rw, height: rect.height)
        ctx.saveGState()
        ctx.addRect(stripe)
        ctx.clip()
        let rg = CGGradient(colorsSpace: nil, colors: [shade(look.ribbon, -0.25), shade(look.ribbon, 0.35), shade(look.ribbon, -0.25)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(rg, start: CGPoint(x: stripe.minX, y: 0), end: CGPoint(x: stripe.maxX, y: 0), options: [])
        ctx.restoreGState()
        return ctx.makeImage()!
    }

    /// Lid with bow; size w × 0.5w, the lid's bottom edge at y = 0.
    static func lid(_ look: Look, width w: CGFloat, scale: CGFloat) -> CGImage {
        let size = CGSize(width: w, height: w * 0.5)
        let ctx = context(size, scale)
        let lid = CGRect(x: 0, y: 0, width: w, height: w * 0.2)
        ctx.setFillColor(shade(look.body, -0.12))
        ctx.fill(lid)
        ctx.setFillColor(shade(look.body, 0.2))
        ctx.fill(CGRect(x: 0, y: lid.maxY - w * 0.05, width: w, height: w * 0.05))
        let rw = w * 0.13
        ctx.setFillColor(rgb(look.ribbon))
        ctx.fill(CGRect(x: w / 2 - rw / 2, y: 0, width: rw, height: lid.height))
        let k = CGPoint(x: w / 2, y: lid.maxY)
        for sign in [CGFloat(-1), 1] {
            ctx.saveGState()
            ctx.translateBy(x: k.x + sign * rw * 1.1, y: k.y + rw * 0.55)
            ctx.rotate(by: sign * 0.45)
            ctx.setFillColor(rgb(look.ribbon))
            ctx.fillEllipse(in: CGRect(x: -rw * 1.3, y: -rw * 0.6, width: rw * 2.6, height: rw * 1.2))
            ctx.setFillColor(shade(look.ribbon, -0.35))
            ctx.fillEllipse(in: CGRect(x: -rw * 0.7, y: -rw * 0.25, width: rw * 1.4, height: rw * 0.5))
            ctx.restoreGState()
        }
        ctx.setFillColor(shade(look.ribbon, -0.15))
        ctx.fillEllipse(in: CGRect(x: k.x - rw * 0.5, y: k.y - rw * 0.1, width: rw, height: rw * 0.9))
        ctx.setFillColor(rgb(0xFFFFFF, 0.95))
        ctx.fillEllipse(in: CGRect(x: w * 0.02, y: lid.maxY - w * 0.05, width: w * 0.38, height: w * 0.11))
        return ctx.makeImage()!
    }
}

/// Ornaments a present can leave for the tree. `style` = kind * 10 + color.
enum OrnamentArt {
    static let colors: [UInt32] = [0xA32D2D, 0xD9A441, 0xE9DCC4, 0x8FB8DE, 0x7A1E2B, 0x0F6E56]
    static let kinds = 8 // bauble, bell, star, snowflake, icicle, cat, pinecone, heart

    static func randomStyle() -> Int { Int.random(in: 0..<kinds) * 10 + Int.random(in: 0..<colors.count) }

    private static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }
    private static func mix(_ hex: UInt32, _ to: CGFloat, _ k: CGFloat) -> CGColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255, g = CGFloat((hex >> 8) & 0xFF) / 255, b = CGFloat(hex & 0xFF) / 255
        return CGColor(srgbRed: r + (to - r) * k, green: g + (to - g) * k, blue: b + (to - b) * k, alpha: 1)
    }
    private static func fill(_ ctx: CGContext, _ path: CGPath, _ colors: [CGColor], _ a: CGPoint, _ b: CGPoint) {
        ctx.saveGState(); ctx.addPath(path); ctx.clip()
        ctx.drawLinearGradient(CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: nil)!, start: a, end: b,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    /// Image size is (2.4r × 3.4r); the hanging point is the top center.
    static func size(radius r: CGFloat) -> CGSize { CGSize(width: r * 2.4, height: r * 3.4) }

    static func image(_ style: Int, radius r: CGFloat, scale: CGFloat) -> CGImage {
        let size = size(radius: r)
        let kind = (style / 10) % kinds
        let hex = colors[(style % 10) % colors.count]
        let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: scale, y: scale)
        ctx.setLineCap(.round)
        let c = CGPoint(x: size.width / 2, y: r * 1.3)
        // Hanging thread.
        ctx.setStrokeColor(rgb(0xD9A441))
        ctx.setLineWidth(max(0.6, r * 0.07))
        ctx.move(to: CGPoint(x: c.x, y: c.y + r * 0.9))
        ctx.addLine(to: CGPoint(x: c.x, y: size.height))
        ctx.strokePath()
        let gold = [rgb(0x8A6420), rgb(0xF6DC93), rgb(0xD9A441), rgb(0x7A5518)]

        switch kind {
        case 1: // bell
            let p = CGMutablePath()
            p.move(to: CGPoint(x: c.x - r * 0.3, y: c.y + r))
            p.addQuadCurve(to: CGPoint(x: c.x - r * 1.05, y: c.y - r * 0.8), control: CGPoint(x: c.x - r * 0.6, y: c.y - r * 0.1))
            p.addQuadCurve(to: CGPoint(x: c.x + r * 1.05, y: c.y - r * 0.8), control: CGPoint(x: c.x, y: c.y - r * 1.05))
            p.addQuadCurve(to: CGPoint(x: c.x + r * 0.3, y: c.y + r), control: CGPoint(x: c.x + r * 0.6, y: c.y - r * 0.1))
            p.closeSubpath()
            fill(ctx, p, gold, CGPoint(x: c.x - r, y: c.y), CGPoint(x: c.x + r, y: c.y))
            ctx.setFillColor(rgb(0x7A5518)); ctx.fillEllipse(in: CGRect(x: c.x - r * 0.2, y: c.y - r * 1.1, width: r * 0.4, height: r * 0.4))
            ctx.setFillColor(rgb(hex)); ctx.fillEllipse(in: CGRect(x: c.x - r * 0.35, y: c.y + r * 0.75, width: r * 0.7, height: r * 0.4))
        case 2: // star
            let p = CGMutablePath()
            for i in 0..<10 {
                let rr = i % 2 == 0 ? r * 1.15 : r * 0.5
                let a = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            p.closeSubpath()
            fill(ctx, p, gold, CGPoint(x: c.x - r, y: c.y + r), CGPoint(x: c.x + r, y: c.y - r))
        case 3: // snowflake
            ctx.setStrokeColor(rgb(0xFFFFFF)); ctx.setLineWidth(r * 0.15)
            for i in 0..<6 {
                let a = CGFloat(i) * .pi / 3 + .pi / 2
                ctx.move(to: c); ctx.addLine(to: CGPoint(x: c.x + cos(a) * r * 1.1, y: c.y + sin(a) * r * 1.1))
                let m = CGPoint(x: c.x + cos(a) * r * 0.62, y: c.y + sin(a) * r * 0.62)
                for s in [CGFloat(-0.7), 0.7] { ctx.move(to: m); ctx.addLine(to: CGPoint(x: m.x + cos(a + s) * r * 0.35, y: m.y + sin(a + s) * r * 0.35)) }
            }
            ctx.strokePath()
        case 4: // icicle
            let p = CGMutablePath()
            p.move(to: CGPoint(x: c.x - r * 0.42, y: c.y + r * 0.9))
            p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r * 1.3), control: CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.2))
            p.addQuadCurve(to: CGPoint(x: c.x + r * 0.42, y: c.y + r * 0.9), control: CGPoint(x: c.x + r * 0.3, y: c.y - r * 0.2))
            p.closeSubpath()
            fill(ctx, p, [rgb(0xE6F1FB, 0.95), rgb(0x85B7EB, 0.8), rgb(0xFFFFFF, 0.95)], CGPoint(x: c.x - r * 0.4, y: c.y), CGPoint(x: c.x + r * 0.4, y: c.y))
        case 5: // black glass cat
            let p = CGMutablePath()
            p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r * 0.85, width: r * 2, height: r * 1.7))
            p.move(to: CGPoint(x: c.x - r * 0.85, y: c.y + r * 0.35)); p.addLine(to: CGPoint(x: c.x - r * 0.7, y: c.y + r * 1.2)); p.addLine(to: CGPoint(x: c.x - r * 0.2, y: c.y + r * 0.78)); p.closeSubpath()
            p.move(to: CGPoint(x: c.x + r * 0.85, y: c.y + r * 0.35)); p.addLine(to: CGPoint(x: c.x + r * 0.7, y: c.y + r * 1.2)); p.addLine(to: CGPoint(x: c.x + r * 0.2, y: c.y + r * 0.78)); p.closeSubpath()
            fill(ctx, p, [rgb(0x55544F), rgb(0x1E1E1C)], CGPoint(x: c.x, y: c.y + r), CGPoint(x: c.x, y: c.y - r))
            ctx.setFillColor(rgb(0xFAC775))
            ctx.fillEllipse(in: CGRect(x: c.x - r * 0.5, y: c.y, width: r * 0.28, height: r * 0.32))
            ctx.fillEllipse(in: CGRect(x: c.x + r * 0.22, y: c.y, width: r * 0.28, height: r * 0.32))
        case 6: // pinecone
            let body = CGRect(x: c.x - r * 0.6, y: c.y - r * 1.15, width: r * 1.2, height: r * 2.1)
            fill(ctx, CGPath(ellipseIn: body, transform: nil), [rgb(0x8A5A2B), rgb(0x5C3A1A)], CGPoint(x: c.x, y: body.maxY), CGPoint(x: c.x, y: body.minY))
            ctx.setStrokeColor(rgb(0x3B2410, 0.8)); ctx.setLineWidth(r * 0.08)
            for row in 0..<5 {
                let y = body.minY + body.height * (0.15 + CGFloat(row) * 0.16)
                for k in [-1.0, 0.0, 1.0] as [CGFloat] {
                    ctx.addArc(center: CGPoint(x: c.x + k * r * 0.3 + (row % 2 == 0 ? r * 0.12 : 0), y: y), radius: r * 0.2,
                               startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false)
                    ctx.strokePath()
                }
            }
            ctx.setFillColor(rgb(0xFFFFFF, 0.95)); ctx.fillEllipse(in: CGRect(x: c.x - r * 0.5, y: body.maxY - r * 0.45, width: r, height: r * 0.45))
        case 7: // glass heart
            let p = CGMutablePath()
            p.move(to: CGPoint(x: c.x, y: c.y - r * 1.0))
            p.addCurve(to: CGPoint(x: c.x, y: c.y + r * 0.55), control1: CGPoint(x: c.x - r * 1.6, y: c.y + r * 0.1), control2: CGPoint(x: c.x - r * 0.6, y: c.y + r * 1.3))
            p.addCurve(to: CGPoint(x: c.x, y: c.y - r * 1.0), control1: CGPoint(x: c.x + r * 0.6, y: c.y + r * 1.3), control2: CGPoint(x: c.x + r * 1.6, y: c.y + r * 0.1))
            fill(ctx, p, [mix(0xC9504B, 1, 0.35), rgb(0xA32D2D), mix(0xA32D2D, 0, 0.4)], CGPoint(x: c.x - r, y: c.y + r), CGPoint(x: c.x + r, y: c.y - r))
            ctx.setFillColor(rgb(0xFFFFFF, 0.7)); ctx.fillEllipse(in: CGRect(x: c.x - r * 0.65, y: c.y + r * 0.15, width: r * 0.35, height: r * 0.22))
        default: // glass bauble
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ctx.clip()
            let g = CGGradient(colorsSpace: nil, colors: [mix(hex, 1, 0.55), rgb(hex), mix(hex, 0, 0.55)] as CFArray, locations: [0, 0.45, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: c.x - r * 0.35, y: c.y + r * 0.35), startRadius: 0, endCenter: c, endRadius: r * 1.05, options: [])
            ctx.restoreGState()
            ctx.setFillColor(rgb(0xFFFFFF, 0.8))
            ctx.fillEllipse(in: CGRect(x: c.x - r * 0.58, y: c.y + r * 0.22, width: r * 0.42, height: r * 0.26))
            ctx.setFillColor(rgb(0xD9A441))
            ctx.fill(CGRect(x: c.x - r * 0.24, y: c.y + r * 0.86, width: r * 0.48, height: r * 0.3))
        }
        return ctx.makeImage()!
    }
}

/// The landed present: click it and it opens; a new ornament floats out and flies to the tree.
final class GiftScene: SKScene {
    private let look: GiftArt.Look
    private let giftWidth: CGFloat
    private let scaleFactor: CGFloat
    private var lid: SKSpriteNode!
    private var opened = false
    var onFinished: (() -> Void)?
    /// Global point (top of the string) and color of the ornament that leaves the box.
    var onOrnament: ((CGPoint, Int) -> Void)?


    init(size: CGSize, look: GiftArt.Look, giftWidth: CGFloat, scale: CGFloat) {
        self.look = look
        self.giftWidth = giftWidth
        self.scaleFactor = scale
        super.init(size: size)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        let w = giftWidth
        let shadow = SKShapeNode(ellipseOf: CGSize(width: w * 1.1, height: w * 0.14))
        shadow.fillColor = NSColor(srgbRed: 0.05, green: 0.27, blue: 0.49, alpha: 0.3)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: size.width / 2, y: 6)
        addChild(shadow)
        let box = SKSpriteNode(texture: SKTexture(cgImage: GiftArt.box(look, width: w, scale: scaleFactor)), size: CGSize(width: w, height: w * 0.8))
        box.anchorPoint = CGPoint(x: 0.5, y: 0)
        box.position = CGPoint(x: size.width / 2, y: 6)
        box.zPosition = 2
        addChild(box)
        lid = SKSpriteNode(texture: SKTexture(cgImage: GiftArt.lid(look, width: w * 1.06, scale: scaleFactor)), size: CGSize(width: w * 1.06, height: w * 0.53))
        lid.anchorPoint = CGPoint(x: 0.5, y: 0)
        lid.position = CGPoint(x: size.width / 2, y: 6 + w * 0.76)
        lid.zPosition = 4
        addChild(lid)
        // A gentle "open me" wiggle every few seconds.
        lid.run(.repeatForever(.sequence([.wait(forDuration: 2.5),
                                          .rotate(toAngle: 0.06, duration: 0.08), .rotate(toAngle: -0.06, duration: 0.12),
                                          .rotate(toAngle: 0, duration: 0.08)])), withKey: "wiggle")
    }

    override func mouseDown(with event: NSEvent) {
        guard !opened else { return }
        opened = true
        lid.removeAction(forKey: "wiggle")
        let w = giftWidth
        lid.run(.group([.moveBy(x: w * 0.55, y: w * 0.9, duration: 0.45), .rotate(byAngle: -0.9, duration: 0.45)]))
        lid.run(.sequence([.wait(forDuration: 0.35), .moveBy(x: w * 0.2, y: -w * 1.2, duration: 0.5), .fadeOut(withDuration: 0.3)]))

        let origin = CGPoint(x: size.width / 2, y: 6 + w * 0.75)
        for _ in 0..<36 {
            let spark = SKShapeNode(circleOfRadius: .random(in: 1.2...2.6))
            spark.fillColor = Bool.random() ? NSColor(srgbRed: 1, green: 0.85, blue: 0.5, alpha: 1) : .white
            spark.strokeColor = .clear
            spark.position = origin
            spark.zPosition = 6
            spark.blendMode = .add
            addChild(spark)
            let a = CGFloat.random(in: 0.3...(CGFloat.pi - 0.3))
            let d = CGFloat.random(in: w * 0.6...w * 1.6)
            spark.run(.sequence([.group([.moveBy(x: cos(a) * d, y: sin(a) * d, duration: 0.8), .fadeOut(withDuration: 0.9)]),
                                 .removeFromParent()]))
        }

        let style = OrnamentArt.randomStyle()
        let r: CGFloat = 9
        let ornament = SKSpriteNode(texture: SKTexture(cgImage: OrnamentArt.image(style, radius: r, scale: scaleFactor)),
                                    size: OrnamentArt.size(radius: r))
        ornament.anchorPoint = CGPoint(x: 0.5, y: 1)
        ornament.position = CGPoint(x: origin.x, y: origin.y + r * 2)
        ornament.setScale(0.3)
        ornament.zPosition = 7
        addChild(ornament)
        ornament.run(.group([.moveBy(x: 0, y: w * 0.9, duration: 0.7), .scale(to: 1, duration: 0.7)]))
        // Timing lives on the scene so it survives the ornament leaving.
        run(.sequence([
            .wait(forDuration: 0.95),
            .run { [weak self, weak ornament] in
                guard let self, let ornament, let window = self.view?.window else { return }
                let global = CGPoint(x: window.frame.minX + ornament.position.x, y: window.frame.minY + ornament.position.y)
                ornament.removeFromParent()
                self.onOrnament?(global, style)
            },
            .wait(forDuration: 0.5),
            .run { [weak self] in
                guard let self, let window = self.view?.window else { return }
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.7
                    window.animator().alphaValue = 0
                }, completionHandler: { [weak self] in self?.onFinished?() })
            }
        ]))
    }
}

/// The snow overlay: takes the first click (so a snowball can be grabbed straight away) without changing the cursor itself.
final class PassThroughSKView: SKView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class ClickableSKView: SKView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
}

/// Small borderless window on the desktop layer that holds one landed present.
final class GiftWindow: NSWindow {
    static let size = CGSize(width: 220, height: 170)
    let giftWidth: CGFloat = 52

    init(bottomCenter p: CGPoint, scale: CGFloat, onOrnament: @escaping (CGPoint, Int) -> Void, onFinished: @escaping (GiftWindow) -> Void) {
        let frame = CGRect(x: p.x - GiftWindow.size.width / 2, y: p.y - 6, width: GiftWindow.size.width, height: GiftWindow.size.height)
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let view = ClickableSKView(frame: CGRect(origin: .zero, size: GiftWindow.size))
        view.allowsTransparency = true
        let scene = GiftScene(size: GiftWindow.size, look: GiftArt.looks.randomElement()!, giftWidth: giftWidth, scale: scale)
        scene.scaleMode = .resizeFill
        scene.onOrnament = onOrnament
        scene.onFinished = { [weak self] in
            guard let self else { return }
            self.orderOut(nil)
            onFinished(self)
        }
        view.presentScene(scene)
        contentView = view
    }
}
