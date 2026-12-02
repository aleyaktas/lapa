import AppKit
import SpriteKit

/// Snow on the Touch Bar: flakes fall and pile along the bottom, a tap throws them up,
/// and after Santa leaves the screen a tiny sleigh runs across the bar.
final class TouchBarScene: SKScene {
    private var heights: [CGFloat] = []
    private let col: CGFloat = 3
    private let pile = SKShapeNode()
    private var flakes: [(node: SKSpriteNode, v: CGVector, phase: CGFloat)] = []
    private var lastTime: TimeInterval = 0
    private var spawnAcc: CGFloat = 0
    private var lastReceived: TimeInterval = 0
    private let flakeTexture: SKTexture = {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            NSGradient(colors: [.white, NSColor.white.withAlphaComponent(0)])?.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
            return true
        }
        return SKTexture(image: image)
    }()

    override func didMove(to view: SKView) {
        backgroundColor = .black
        heights = Array(repeating: 0, count: Int(size.width / col) + 2)
        pile.fillColor = .white
        pile.strokeColor = NSColor(srgbRed: 0.52, green: 0.72, blue: 0.92, alpha: 0.6)
        pile.lineWidth = 0.5
        pile.zPosition = 2
        addChild(pile)
    }

    private func addFlake(at p: CGPoint, v: CGVector, r: CGFloat) {
        guard flakes.count < 260 else { return }
        let n = SKSpriteNode(texture: flakeTexture, size: CGSize(width: r * 2.4, height: r * 2.4))
        n.position = p
        n.zPosition = 3
        addChild(n)
        flakes.append((n, v, .random(in: 0...6)))
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = CGFloat(lastTime == 0 ? 1.0 / 30 : min(0.1, currentTime - lastTime))
        lastTime = currentTime
        // Its own light snowfall only when nothing has come down from the screen for a while.
        if currentTime - lastReceived > 3 { spawnAcc += dt * size.width / 1000 * 22 }
        while spawnAcc >= 1 {
            spawnAcc -= 1
            addFlake(at: CGPoint(x: .random(in: 0...size.width), y: size.height + 2), v: CGVector(dx: 4, dy: -.random(in: 7...14)), r: .random(in: 0.5...1.3))
        }
        var i = flakes.count - 1
        while i >= 0 {
            var f = flakes[i]
            f.phase += dt * 2
            var p = f.node.position
            if f.v.dy > -40 && f.v.dy < 0 { p.x += sin(f.phase) * 5 * dt }
            f.v.dy -= f.v.dy > -14 ? 25 * dt : 0
            p.x += f.v.dx * dt
            p.y += f.v.dy * dt
            let c = max(0, min(heights.count - 1, Int(p.x / col)))
            if p.y <= heights[c] {
                heights[c] = min(6, heights[c] + 0.35)
                f.node.removeFromParent()
                flakes.remove(at: i)
            } else if p.x < -10 || p.x > size.width + 10 {
                f.node.removeFromParent()
                flakes.remove(at: i)
            } else {
                f.node.position = p
                flakes[i] = f
            }
            i -= 1
        }
        for k in 0..<(heights.count - 1) {
            let d = heights[k] - heights[k + 1]
            if abs(d) > 0.8 { heights[k] -= d * 0.2; heights[k + 1] += d * 0.2 }
        }
        let path = CGMutablePath()
        path.move(to: .zero)
        for (k, h) in heights.enumerated() { path.addLine(to: CGPoint(x: CGFloat(k) * col, y: h)) }
        path.addLine(to: CGPoint(x: size.width, y: 0))
        path.closeSubpath()
        pile.path = path
    }

    /// Snow arriving from the bottom edge of the screen.
    func receive(xFraction: CGFloat, vx: CGFloat, r: CGFloat) {
        lastReceived = lastTime
        addFlake(at: CGPoint(x: xFraction * size.width, y: size.height + 2), v: CGVector(dx: vx * 0.25, dy: -.random(in: 10...16)), r: min(1.4, max(0.5, r * 0.5)))
    }

    /// A finger on the bar throws the snow there up into the air.
    func poke(at x: CGFloat) {
        let c = Int(x / col)
        for k in max(0, c - 6)...min(heights.count - 1, c + 6) where heights[k] > 0.3 {
            let amount = heights[k]
            heights[k] = 0
            for _ in 0..<Int(amount * 2 + 1) {
                addFlake(at: CGPoint(x: CGFloat(k) * col, y: amount), v: CGVector(dx: .random(in: -40...40), dy: .random(in: 30...70)), r: .random(in: 0.6...1.3))
            }
        }
    }

    func runSleigh() {
        let scale: CGFloat = 2
        let sw: CGFloat = 38, dw: CGFloat = 24
        let team = SKNode()
        team.zPosition = 5
        let sleigh = SKSpriteNode(texture: SKTexture(cgImage: SleighArt.sleigh(width: sw, scale: scale)), size: CGSize(width: sw, height: sw * SleighArt.sleighAspect))
        sleigh.anchorPoint = .zero
        team.addChild(sleigh)
        let poses = (0..<2).map { SKTexture(cgImage: SleighArt.reindeer(width: dw, scale: scale, pose: $0, redNose: $0 == 0)) }
        for k in 0..<2 {
            let deer = SKSpriteNode(texture: poses[k], size: CGSize(width: dw, height: dw * SleighArt.deerAspect))
            deer.anchorPoint = .zero
            deer.position = CGPoint(x: sw + CGFloat(k) * dw * 0.95, y: 3)
            deer.run(.repeatForever(.animate(with: k == 0 ? poses : poses.reversed(), timePerFrame: 0.12)))
            team.addChild(deer)
        }
        team.position = CGPoint(x: -sw - dw * 2, y: 1)
        addChild(team)
        let sparkle = SKAction.run { [weak self, weak team] in
            guard let self, let team else { return }
            self.addFlake(at: CGPoint(x: team.position.x + 3, y: team.position.y + 10), v: CGVector(dx: -12, dy: .random(in: -4...6)), r: 0.9)
        }
        team.run(.repeatForever(.sequence([sparkle, .wait(forDuration: 0.04)])), withKey: "sparkle")
        team.run(.sequence([.moveTo(x: size.width + 10, duration: 4.5), .removeFromParent()]))
    }
}

final class TouchBarSKView: SKView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        allowedTouchTypes = [.direct]
    }
    required init?(coder: NSCoder) { fatalError() }
    override func touchesBegan(with event: NSEvent) { handle(event) }
    override func touchesMoved(with event: NSEvent) { handle(event) }
    private func handle(_ event: NSEvent) {
        for touch in event.touches(matching: [.began, .moved], in: self) {
            (scene as? TouchBarScene)?.poke(at: touch.location(in: self).x)
        }
    }
}

/// Shows Lapa on the Touch Bar all the time via the system-modal bar (private API, as Touch Bar utilities do).
final class TouchBarSnow: NSObject, NSTouchBarDelegate {
    private static let snowID = NSTouchBarItem.Identifier("app.lapa.snow")
    private static let trayID = NSTouchBarItem.Identifier("app.lapa.tray")
    private let bar = NSTouchBar()
    private(set) var scene: TouchBarScene?

    func install() {
        bar.delegate = self
        bar.defaultItemIdentifiers = [TouchBarSnow.snowID]

        let tray = NSCustomTouchBarItem(identifier: TouchBarSnow.trayID)
        tray.view = NSButton(title: "❄︎", target: self, action: #selector(present))
        let addTray = NSSelectorFromString("addSystemTrayItem:")
        if (NSTouchBarItem.self as AnyObject).responds(to: addTray) {
            _ = (NSTouchBarItem.self as AnyObject).perform(addTray, with: tray)
        }
        if let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_LAZY) {
            typealias Presence = @convention(c) (CFString, Bool) -> Void
            typealias CloseBox = @convention(c) (Bool) -> Void
            if let sym = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") {
                unsafeBitCast(sym, to: Presence.self)(TouchBarSnow.trayID.rawValue as CFString, true)
            }
            if let sym = dlsym(dfr, "DFRSystemModalShowsCloseBoxWhenFrontMost") {
                unsafeBitCast(sym, to: CloseBox.self)(true)
            }
        }
        present()
    }

    @objc func present() {
        let cls = NSTouchBar.self as AnyObject
        for name in ["presentSystemModalTouchBar:systemTrayItemIdentifier:", "presentSystemModalFunctionBar:systemTrayItemIdentifier:"] {
            let sel = NSSelectorFromString(name)
            if cls.responds(to: sel) {
                _ = cls.perform(sel, with: bar, with: TouchBarSnow.trayID.rawValue as NSString)
                return
            }
        }
        NSLog("Lapa: system-modal Touch Bar API not available")
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == TouchBarSnow.snowID else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        let size = CGSize(width: 900, height: 30)
        let view = TouchBarSKView(frame: CGRect(origin: .zero, size: size))
        view.preferredFramesPerSecond = 30
        view.widthAnchor.constraint(equalToConstant: size.width).isActive = true
        let scene = TouchBarScene(size: size)
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        self.scene = scene
        item.view = view
        return item
    }
}
