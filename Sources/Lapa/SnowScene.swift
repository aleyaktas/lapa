import AppKit
import SpriteKit

/// Snow resting on top of one surface (a window's top edge, a widget, the Dock).
final class Pile {
    var frame: CGRect
    var h: [CGFloat]
    var visible: [Bool]
    let col: CGFloat
    let maxHeight: CGFloat
    let spillsAtEdges: Bool
    /// The surface's corner radius: snow drapes down the rounded corners instead of floating past them.
    var cornerRadius: CGFloat = 12
    var order = 0
    var dirty = true
    var leftSpill: CGFloat = 0
    var rightSpill: CGFloat = 0
    let node = SKShapeNode()
    let shadow = SKShapeNode()
    private var grain: [CGFloat]

    static let fill: SKTexture = {
        let image = NSImage(size: NSSize(width: 4, height: 64), flipped: false) { rect in
            NSGradient(colors: [NSColor(srgbRed: 0.8, green: 0.87, blue: 0.95, alpha: 1), .white, .white],
                       atLocations: [0, 0.55, 1], colorSpace: .sRGB)?.draw(in: rect, angle: 90)
            return true
        }
        return SKTexture(image: image)
    }()

    init(frame: CGRect, col: CGFloat, maxHeight: CGFloat, spillsAtEdges: Bool, parent: SKNode) {
        self.frame = frame
        self.col = col
        self.maxHeight = maxHeight
        self.spillsAtEdges = spillsAtEdges
        let n = max(2, Int(frame.width / col) + 1)
        h = Array(repeating: 0, count: n)
        visible = Array(repeating: true, count: n)
        grain = (0..<n).map { _ in CGFloat.random(in: 0...1) }
        shadow.fillColor = NSColor(srgbRed: 0.02, green: 0.1, blue: 0.2, alpha: 0.22)
        shadow.strokeColor = .clear
        shadow.zPosition = 4.9
        node.fillColor = .white
        node.fillTexture = Pile.fill
        node.strokeColor = NSColor(srgbRed: 0.75, green: 0.84, blue: 0.94, alpha: 0.6)
        node.lineWidth = 0.6
        node.zPosition = 5
        parent.addChild(shadow)
        parent.addChild(node)
    }

    var count: Int { h.count }
    var top: CGFloat { frame.maxY }

    func x(_ i: Int) -> CGFloat { min(frame.maxX, frame.minX + CGFloat(i) * col) }

    func index(at x: CGFloat) -> Int? {
        guard x >= frame.minX, x <= frame.maxX else { return nil }
        return min(count - 1, max(0, Int(((x - frame.minX) / col).rounded())))
    }

    /// How far below the flat top the surface sits at column i (the rounded corner).
    func drop(_ i: Int) -> CGFloat {
        let R = min(cornerRadius, frame.width / 2)
        let d = min(x(i) - frame.minX, frame.maxX - x(i))
        guard d < R else { return 0 }
        let k = R - d
        return R - sqrt(max(0, R * R - k * k))
    }

    /// Where snow at column i stops: the resting top of the pile.
    func surface(_ i: Int) -> CGFloat { top - drop(i) + h[i] }

    /// Snow can't build up much on the steep part of a rounded corner.
    func capacity(_ i: Int) -> CGFloat {
        let R = min(cornerRadius, frame.width / 2)
        let d = min(x(i) - frame.minX, frame.maxX - x(i))
        guard R > 0, d < R else { return maxHeight }
        return maxHeight * max(0.12, pow(d / R, 0.8))
    }

    func resize(toWidth width: CGFloat) {
        let n = max(2, Int(width / col) + 1)
        guard n != count else { return }
        let old = h
        h = (0..<n).map { i in old[min(old.count - 1, Int(Double(i) / Double(n - 1) * Double(old.count - 1)))] }
        visible = Array(repeating: true, count: n)
        grain = (0..<n).map { _ in CGFloat.random(in: 0...1) }
    }

    func rebuildPath() {
        let path = CGMutablePath()
        let under = CGMutablePath()
        var i = 0
        while i < count {
            guard visible[i], h[i] > 0.25 else { i += 1; continue }
            var j = i
            while j + 1 < count, visible[j + 1], h[j + 1] > 0.25 { j += 1 }
            let start = max(0, i - 1), end = min(count - 1, j + 1)
            func y(_ k: Int) -> CGFloat { top - drop(k) + h[k] + (h[k] > 1.5 ? grain[k] * min(h[k] * 0.08, 0.7) : 0) }
            path.move(to: CGPoint(x: x(start), y: top - drop(start)))
            var prev = CGPoint(x: x(start), y: y(start))
            path.addLine(to: prev)
            for k in (start + 1)...end {
                let p = CGPoint(x: x(k), y: y(k))
                path.addQuadCurve(to: CGPoint(x: (prev.x + p.x) / 2, y: (prev.y + p.y) / 2), control: prev)
                prev = p
            }
            path.addLine(to: prev)
            for k in stride(from: end, through: start, by: -1) { path.addLine(to: CGPoint(x: x(k), y: top - drop(k))) }
            path.closeSubpath()
            // A soft contact shadow just under the snow line.
            under.move(to: CGPoint(x: x(start), y: top - drop(start) + 0.5))
            for k in start...end { under.addLine(to: CGPoint(x: x(k), y: top - drop(k) - min(2.2, h[k] * 0.25))) }
            for k in stride(from: end, through: start, by: -1) { under.addLine(to: CGPoint(x: x(k), y: top - drop(k) + 0.5)) }
            under.closeSubpath()
            i = j + 2
        }
        node.path = path
        shadow.path = under
        dirty = false
    }
}

struct Flake {
    var p: CGPoint
    var v: CGVector
    var r: CGFloat
    var debris: Bool
    var phase: CGFloat
    var skip: Pile?
    var skipUntil: TimeInterval
    var ghostUntil: TimeInterval = 0
    let node: SKSpriteNode
}

final class SnowScene: SKScene {
    var intensity: Double = 0.5
    /// Normalized wind from the Rüzgâr panel (length 0...1); 1 means a strong blizzard.
    var wind = CGVector(dx: 0.12, dy: 0)
    private var windSpeed: CGFloat { 150 }

    private let screenFrame: CGRect
    private let screen: NSScreen
    private var dockFrame: CGRect?
    private var lastDockCheck: TimeInterval = -10
    private let mainHeight: CGFloat
    private let texture: SKTexture
    private var flakes: [Flake] = []
    private var pool: [SKSpriteNode] = []
    private var piles: [CGWindowID: Pile] = [:]
    private var ordered: [Pile] = []
    private var windows: [TrackedWindow] = []
    private var ground: Pile!
    private var lastTime: TimeInterval = 0
    private var now: TimeInterval = 0
    private var lastPoll: TimeInterval = 0
    private var spawnAcc: Double = 0
    private var mouseLast: CGPoint?
    private let maxFlakes = 2200

    init(size: CGSize, screen: NSScreen) {
        screenFrame = screen.frame
        self.screen = screen
        mainHeight = NSScreen.screens[0].frame.height
        texture = SnowScene.makeFlakeTexture()
        super.init(size: size)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        ground = Pile(frame: CGRect(x: 0, y: -1, width: size.width, height: 1), col: 4, maxHeight: 0, spillsAtEdges: false, parent: self)
        ground.order = Int.max
    }

    static func makeFlakeTexture() -> SKTexture {
        let s: CGFloat = 32
        let image = NSImage(size: NSSize(width: s, height: s), flipped: false) { rect in
            let gradient = NSGradient(colors: [.white, NSColor.white.withAlphaComponent(0.85), NSColor.white.withAlphaComponent(0)],
                                      atLocations: [0, 0.45, 1], colorSpace: .sRGB)
            gradient?.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
            return true
        }
        return SKTexture(image: image)
    }

    // MARK: Public controls

    func clearSnow() {
        for pile in piles.values { pile.h = pile.h.map { _ in 0 }; pile.dirty = true }
        ground.h = ground.h.map { _ in 0 }
        ground.dirty = true
    }

    // MARK: Loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 1.0 / 60 : min(1.0 / 20, currentTime - lastTime)
        lastTime = currentTime
        now = currentTime

        if currentTime - lastPoll > 0.04 {
            poll(dt: max(0.016, currentTime - lastPoll))
            lastPoll = currentTime
        }
        spawnSky(dt: dt)
        // Santa only comes on his own once the snow has really piled up, and not more than every 15 minutes.
        if nextSleigh == 0 { nextSleigh = currentTime + 900 }
        if currentTime > nextSleigh, Int(currentTime) % 10 == 0, snowLoad() > 11 {
            launchSleigh()
            nextSleigh = currentTime + 900
        }
        sweepWithMouse(dt: dt)
        updateSnowballs(dt: CGFloat(dt))
        stepFlakes(dt: CGFloat(dt))
        for pile in ordered { blow(pile, dt: CGFloat(dt)); relax(pile) }
        relax(ground)
        for pile in ordered where pile.dirty { pile.rebuildPath() }
        if ground.dirty { ground.rebuildPath() }
    }

    // MARK: Windows

    private func poll(dt: TimeInterval) {
        var snapshot = WindowTracker.snapshot(screenFrame: screenFrame, mainHeight: mainHeight)
        if now - lastDockCheck > 2 {
            dockFrame = DockGeometry.frame(for: screen)
            lastDockCheck = now
        }
        if let dock = dockFrame { snapshot.insert(TrackedWindow(id: DockGeometry.surfaceID, frame: dock), at: 0) }
        var seen = Set<CGWindowID>()
        let massVanish = !windows.isEmpty && snapshot.count < windows.count / 2

        for (idx, w) in snapshot.enumerated() {
            seen.insert(w.id)
            if let pile = piles[w.id] {
                let old = pile.frame
                let dx = w.frame.minX - old.minX
                let dy = w.frame.maxY - old.maxY
                if w.frame.width != old.width { pile.resize(toWidth: w.frame.width) }
                if dx != 0 || dy != 0 {
                    let vx = dx / CGFloat(dt), vy = dy / CGFloat(dt)
                    let speed = hypot(vx, vy)
                    if speed > 150 {
                        shed(pile, fraction: min(0.55, (speed - 150) / 2600), vel: CGVector(dx: -vx * 0.25, dy: max(0, vy) * 0.2))
                        spillTrailingEdge(pile, vx: vx)
                    }
                    if vy < -400 { shed(pile, fraction: 0.35, vel: CGVector(dx: 0, dy: vy * 0.3)) }
                }
                pile.frame = w.frame
                pile.order = idx
                pile.dirty = true
            } else {
                let pile = Pile(frame: w.frame, col: 3, maxHeight: 28, spillsAtEdges: true, parent: self)
                pile.cornerRadius = w.id == DockGeometry.surfaceID ? 18 : (w.frame.width < 400 && w.frame.height < 400 ? 22 : 14)
                pile.order = idx
                piles[w.id] = pile
            }
        }
        for (id, pile) in piles where !seen.contains(id) {
            if !massVanish { shed(pile, fraction: 1, vel: CGVector(dx: 0, dy: -30)) }
            pile.node.removeFromParent()
            pile.shadow.removeFromParent()
            piles.removeValue(forKey: id)
        }
        windows = snapshot
        ordered = piles.values.sorted { $0.order < $1.order }
        for pile in ordered { updateVisibility(pile) }
    }

    private func updateVisibility(_ pile: Pile) {
        let front = windows.prefix(pile.order).map(\.frame)
        for i in 0..<pile.count {
            let p = CGPoint(x: pile.x(i), y: pile.top + 1)
            pile.visible[i] = !front.contains { $0.insetBy(dx: -1, dy: -1).contains(p) }
        }
    }

    private func covered(_ p: CGPoint, before order: Int) -> Bool {
        windows.prefix(order).contains { $0.frame.contains(p) }
    }

    // MARK: Flakes

    private func makeFlake(at p: CGPoint, v: CGVector, r: CGFloat, debris: Bool, skip: Pile? = nil, ghostFor: TimeInterval = 0) {
        guard flakes.count < maxFlakes else { return }
        let node = pool.popLast() ?? SKSpriteNode(texture: texture)
        node.size = CGSize(width: r * 2.6, height: r * 2.6)
        node.alpha = debris ? 0.95 : min(1, 0.45 + r * 0.18)
        node.colorBlendFactor = 0
        node.position = p
        node.zPosition = r > 1.6 ? 6 : 4
        if node.parent == nil { addChild(node) }
        flakes.append(Flake(p: p, v: v, r: r, debris: debris, phase: .random(in: 0...(2 * .pi)),
                            skip: skip, skipUntil: now + 0.35, ghostUntil: now + ghostFor, node: node))
    }

    private func spawnSky(dt: TimeInterval) {
        // Flakes drift with the wind while falling, so the spawn band reaches upwind to keep every edge snowy.
        let drift = wind.dx * windSpeed + 4
        let upwind = min(size.width, abs(drift) * size.height / 34)
        let lo: CGFloat = drift >= 0 ? -upwind : -40
        let hi: CGFloat = drift >= 0 ? size.width + 40 : size.width + upwind
        spawnAcc += intensity * Double((hi - lo) / 1440) * 70 * dt
        while spawnAcc >= 1 {
            spawnAcc -= 1
            let r = CGFloat.random(in: 0.9...3.0)
            let p = CGPoint(x: .random(in: lo...hi), y: size.height + 8)
            makeFlake(at: p, v: CGVector(dx: 0, dy: -(22 + r * 13)), r: r, debris: false)
        }
    }

    /// Wind pushes resting snow downwind; strong wind lifts loose spindrift off the tops.
    private func blow(_ pile: Pile, dt: CGFloat) {
        let w = wind.dx
        guard abs(w) > 0.08, pile.count > 2 else { return }
        let rate = min(0.5, abs(w) * 0.9 * dt)
        if w > 0 {
            for i in stride(from: pile.count - 2, through: 0, by: -1) where pile.h[i] > 0.6 {
                let m = pile.h[i] * rate * 0.5
                pile.h[i] -= m
                pile.h[i + 1] += m
            }
        } else {
            for i in 1..<pile.count where pile.h[i] > 0.6 {
                let m = pile.h[i] * rate * 0.5
                pile.h[i] -= m
                pile.h[i - 1] += m
            }
        }
        if abs(w) > 0.45 {
            let gusts = Int(CGFloat(pile.count) * (abs(w) - 0.45) * dt * 0.6 + CGFloat.random(in: 0...1))
            for _ in 0..<gusts {
                let i = Int.random(in: 0..<pile.count)
                guard pile.visible[i], pile.h[i] > 1.5 else { continue }
                pile.h[i] -= 0.8
                makeFlake(at: CGPoint(x: pile.x(i), y: pile.top + pile.h[i] + 1),
                          v: CGVector(dx: w * windSpeed * .random(in: 0.6...1.2), dy: .random(in: 10...50)),
                          r: .random(in: 1.0...1.8), debris: true, skip: pile)
            }
        }
        pile.dirty = true
    }

    private func stepFlakes(dt: CGFloat) {
        let gust = CGFloat(1 + 0.35 * sin(now * 0.23) + 0.15 * sin(now * 0.71))
        let airX = (wind.dx * windSpeed + 4) * gust
        let airY = wind.dy * windSpeed * 0.35
        var i = flakes.count - 1
        while i >= 0 {
            var f = flakes[i]
            if f.debris {
                f.v.dy = max(f.v.dy - 520 * dt, -165)
                f.v.dx += (airX - f.v.dx) * min(1, dt * 3.5)
                f.phase += dt * 2.2
                if f.v.dy > -140 { f.p.x += sin(f.phase) * 10 * dt }
            } else {
                f.phase += dt * 1.4
                f.v.dx = airX + sin(f.phase) * 14
                f.p.y += airY * dt
            }
            let y0 = f.p.y
            f.p.x += f.v.dx * dt
            f.p.y += f.v.dy * dt

            if y0 > 0, f.p.y <= 0 {
                // Leaving through the bottom edge: the snow keeps falling onto the Touch Bar.
                onFlakeLeftBottom?(f.p.x / size.width, f.v.dx, f.r)
                recycle(i)
                i -= 1
                continue
            }
            if f.r >= 1.5 || f.debris, let (pile, idx) = hit(f, y0: y0), pile !== ground {
                deposit(pile, idx, amount: f.debris ? 1.0 : f.r * 0.5)
                recycle(i)
                i -= 1
                continue
            }
            if f.p.y < -12 || f.p.y > size.height + 60 || f.p.x < -size.width || f.p.x > size.width * 2 {
                recycle(i)
                i -= 1
                continue
            }
            f.node.position = f.p
            flakes[i] = f
            i -= 1
        }
    }

    private func hit(_ f: Flake, y0: CGFloat) -> (Pile, Int)? {
        if now < f.ghostUntil { return nil }
        for pile in ordered + [ground!] {
            if let s = f.skip, s === pile, now < f.skipUntil { continue }
            guard let idx = pile.index(at: f.p.x), pile.visible[idx] else { continue }
            let surface = pile.surface(idx)
            if y0 >= surface - 1.5, f.p.y <= surface {
                if pile !== ground, covered(CGPoint(x: f.p.x, y: surface), before: pile.order) { continue }
                return (pile, idx)
            }
        }
        return nil
    }

    private func recycle(_ i: Int) {
        let node = flakes[i].node
        node.removeFromParent()
        pool.append(node)
        flakes.swapAt(i, flakes.count - 1)
        flakes.removeLast()
    }

    // MARK: Piles

    private func deposit(_ pile: Pile, _ idx: Int, amount: CGFloat) {
        pile.h[idx] += amount * 0.6
        if idx > 0 { pile.h[idx - 1] += amount * 0.2 }
        if idx + 1 < pile.count { pile.h[idx + 1] += amount * 0.2 }
        pile.dirty = true
    }

    private func relax(_ pile: Pile) {
        let repose: CGFloat = 1.1
        var changed = false
        for i in 0..<(pile.count - 1) {
            let d = pile.h[i] - pile.h[i + 1]
            if abs(d) > repose {
                let m = (abs(d) - repose) * 0.25 * (d > 0 ? 1 : -1)
                pile.h[i] -= m
                pile.h[i + 1] += m
                changed = true
            }
        }
        for i in 0..<pile.count {
            let cap = pile.capacity(i)
            guard pile.h[i] > cap else { continue }
            let extra = pile.h[i] - cap
            pile.h[i] = cap
            // Corner excess slides inward onto the flat part; it only spills once the inside is full too.
            let inward = i < pile.count / 2 ? i + 1 : i - 1
            if inward >= 0, inward < pile.count, pile.h[inward] + extra <= pile.capacity(inward) {
                pile.h[inward] += extra
            } else if pile.spillsAtEdges, CGFloat.random(in: 0...1) < 0.04 {
                // A full roof mostly packs down; only now and then a little clump slips off the edge.
                if i < pile.count / 2 { pile.leftSpill += extra * 20 } else { pile.rightSpill += extra * 20 }
            }
            changed = true
        }
        if pile.spillsAtEdges {
            let edge: CGFloat = pile.maxHeight * 0.5
            let last = pile.count - 1
            if pile.h[0] > edge {
                let amt = (pile.h[0] - edge) * 0.2
                pile.h[0] -= amt
                pile.leftSpill += amt
                changed = true
            }
            if pile.h[last] > edge {
                let amt = (pile.h[last] - edge) * 0.2
                pile.h[last] -= amt
                pile.rightSpill += amt
                changed = true
            }
            if pile.leftSpill > 2.5, pile.visible[0] {
                pile.leftSpill = 0
                for _ in 0..<6 {
                makeFlake(at: CGPoint(x: pile.frame.minX - 1, y: pile.top - pile.drop(0) + 1), v: CGVector(dx: -.random(in: 4...14) + wind.dx * windSpeed * 0.6, dy: -6),
                          r: .random(in: 0.7...1.3), debris: true, skip: pile)
                }
            }
            if pile.rightSpill > 2.5, pile.visible[last] {
                pile.rightSpill = 0
                for _ in 0..<6 {
                makeFlake(at: CGPoint(x: pile.frame.maxX + 1, y: pile.top - pile.drop(last) + 1), v: CGVector(dx: .random(in: 4...14) + wind.dx * windSpeed * 0.6, dy: -6),
                          r: .random(in: 0.7...1.3), debris: true, skip: pile)
                }
            }
        }
        if changed { pile.dirty = true }
    }

    private func shed(_ pile: Pile, fraction: CGFloat, vel: CGVector) {
        for i in 0..<pile.count where pile.h[i] > 0.4 && pile.visible[i] {
            let amount = pile.h[i] * fraction
            pile.h[i] -= amount
            var n = amount / 0.8
            while n > 0 {
                if n >= 1 || CGFloat.random(in: 0...1) < n {
                    let p = CGPoint(x: pile.x(i) + .random(in: -1.5...1.5), y: pile.top + .random(in: 0...max(1, pile.h[i] + amount)))
                    let v = CGVector(dx: vel.dx + .random(in: -40...40), dy: vel.dy + .random(in: 10...80))
                    makeFlake(at: p, v: v, r: .random(in: 0.8...1.8), debris: true, skip: pile)
                }
                n -= 1
            }
        }
        pile.dirty = true
    }

    private func spillTrailingEdge(_ pile: Pile, vx: CGFloat) {
        guard abs(vx) > 150 else { return }
        let span = min(pile.count, 8)
        let range = vx > 0 ? 0..<span : (pile.count - span)..<pile.count
        let edgeX = vx > 0 ? pile.frame.minX : pile.frame.maxX
        for i in range where pile.h[i] > 0.5 {
            let amt = pile.h[i] * 0.5
            pile.h[i] -= amt
            makeFlake(at: CGPoint(x: edgeX, y: pile.top + pile.h[i]), v: CGVector(dx: -vx * 0.15, dy: 20),
                      r: .random(in: 1.5...2.6), debris: true, skip: pile)
        }
    }

    private func sweepWithMouse(dt: TimeInterval) {
        let g = NSEvent.mouseLocation
        let m = CGPoint(x: g.x - screenFrame.minX, y: g.y - screenFrame.minY)
        defer { mouseLast = m }
        guard let last = mouseLast else { return }
        let v = CGVector(dx: (m.x - last.x) / CGFloat(dt), dy: (m.y - last.y) / CGFloat(dt))
        guard hypot(v.dx, v.dy) > 260 else { return }
        for pile in ordered + [ground!] {
            guard let c = pile.index(at: m.x) else { continue }
            let surface = pile.surface(c)
            guard m.y >= pile.top - 4, m.y <= surface + 8 else { continue }
            if pile !== ground, covered(m, before: pile.order) { continue }
            for i in max(0, c - 3)...min(pile.count - 1, c + 3) where pile.h[i] > 0.4 {
                let amt = pile.h[i] * 0.85
                pile.h[i] -= amt
                var n = amt / 1.4
                while n > 0 {
                    if n >= 1 || CGFloat.random(in: 0...1) < n {
                        makeFlake(at: CGPoint(x: pile.x(i), y: pile.top + pile.h[i] + 1),
                                  v: CGVector(dx: v.dx * 0.35 + .random(in: -30...30), dy: abs(v.dx) * 0.12 + .random(in: 40...120)),
                                  r: .random(in: 1.3...2.5), debris: true, skip: pile)
                    }
                    n -= 1
                }
            }
            pile.dirty = true
        }
    }

    // MARK: Sleigh

    private var sleighTeam: SKNode?
    // Snowball state (used by the extension below).
    var balls: [Snowball] = []
    var rolling: Snowball?
    var carrying: Snowball?
    var wasPressed = false
    var rollLast: CGPoint?
    var screenFrameOrigin: CGPoint { screenFrame.origin }
    /// Called when three stacked snowballs become a snowman.
    var onSnowmanBuilt: (() -> Void)?

    func makeSnowPuff(at p: CGPoint, sparkle: Bool = false) {
        makeFlake(at: p, v: CGVector(dx: .random(in: -70...70), dy: .random(in: 30...140)), r: .random(in: 1.0...2.0), debris: true, ghostFor: 0.6)
        if sparkle, let last = flakes.last {
            last.node.color = NSColor(srgbRed: 1, green: 0.85, blue: 0.5, alpha: 1)
            last.node.colorBlendFactor = 0.8
        }
    }
    /// Called with the landing point (scene coordinates) when a dropped present reaches the ground.
    var onGiftLanded: ((CGPoint) -> Void)?
    /// Called when Santa has left the screen (the Touch Bar picks him up).
    var onSleighFinished: (() -> Void)?
    /// A flake fell out of the bottom of the screen: horizontal position (0...1), sideways speed, size.
    var onFlakeLeftBottom: ((CGFloat, CGFloat, CGFloat) -> Void)?
    private var nextSleigh: TimeInterval = 0

    /// Average snow depth on the big surfaces near the top of the screen.
    private func snowLoad() -> CGFloat {
        let big = ordered.filter { $0.frame.width > 200 && $0.top > size.height * 0.35 }
        guard !big.isEmpty else { return 0 }
        return big.map { $0.h.reduce(0, +) / CGFloat($0.count) }.reduce(0, +) / CGFloat(big.count)
    }

    /// Santa flies across the top of the screen, sweeping snow off whatever lies in his path.
    func launchSleigh() {
        guard sleighTeam == nil else { return }
        let scale = view?.window?.backingScaleFactor ?? 2
        let sw = size.height * 0.13
        let dw = sw * 0.62
        let team = SKNode()
        team.zPosition = 20
        addChild(team)
        sleighTeam = team

        let sleigh = SKSpriteNode(texture: SKTexture(cgImage: SleighArt.sleigh(width: sw, scale: scale)),
                                  size: CGSize(width: sw, height: sw * SleighArt.sleighAspect))
        sleigh.anchorPoint = CGPoint(x: 0, y: 0)
        team.addChild(sleigh)

        let poses = (0..<2).map { SKTexture(cgImage: SleighArt.reindeer(width: dw, scale: scale, pose: $0, redNose: false)) }
        let lead = (0..<2).map { SKTexture(cgImage: SleighArt.reindeer(width: dw, scale: scale, pose: $0, redNose: true)) }
        let deerSize = CGSize(width: dw, height: dw * SleighArt.deerAspect)
        let deer1 = SKSpriteNode(texture: poses[0], size: deerSize)
        deer1.anchorPoint = .zero
        deer1.position = CGPoint(x: sw * 1.02, y: sw * 0.12)
        let deer2 = SKSpriteNode(texture: lead[1], size: deerSize)
        deer2.anchorPoint = .zero
        deer2.position = CGPoint(x: sw * 1.02 + dw * 0.95, y: sw * 0.17)
        team.addChild(deer1)
        team.addChild(deer2)
        deer1.run(.repeatForever(.animate(with: poses, timePerFrame: 0.14)))
        deer2.run(.repeatForever(.animate(with: [lead[1], lead[0]], timePerFrame: 0.14)))
        for (d, phase) in [(deer1, 0.0), (deer2, 0.14)] {
            let bob = SKAction.sequence([.moveBy(x: 0, y: sw * 0.03, duration: 0.14), .moveBy(x: 0, y: -sw * 0.03, duration: 0.14)])
            d.run(.sequence([.wait(forDuration: phase), .repeatForever(bob)]))
        }

        let reins = CGMutablePath()
        let hand = CGPoint(x: sw * 0.69, y: sw * 0.36)
        reins.move(to: hand)
        reins.addQuadCurve(to: CGPoint(x: deer1.position.x + dw * 0.68, y: deer1.position.y + dw * 0.42),
                           control: CGPoint(x: sw * 0.95, y: sw * 0.26))
        reins.move(to: CGPoint(x: deer1.position.x + dw * 0.72, y: deer1.position.y + dw * 0.44))
        reins.addQuadCurve(to: CGPoint(x: deer2.position.x + dw * 0.68, y: deer2.position.y + dw * 0.42),
                           control: CGPoint(x: deer2.position.x + dw * 0.2, y: deer2.position.y + dw * 0.3))
        let reinNode = SKShapeNode(path: reins)
        reinNode.strokeColor = NSColor(srgbRed: 0.9, green: 0.71, blue: 0.35, alpha: 0.9)
        reinNode.lineWidth = max(1, sw * 0.01)
        reinNode.zPosition = -1
        team.addChild(reinNode)

        let trail = SKEmitterNode()
        trail.particleTexture = texture
        trail.particleBirthRate = 90
        trail.particleLifetime = 1.6
        trail.particleLifetimeRange = 0.6
        trail.particleSpeed = 18
        trail.particleSpeedRange = 12
        trail.emissionAngle = .pi
        trail.emissionAngleRange = 0.6
        trail.yAcceleration = -14
        trail.particleAlpha = 0.95
        trail.particleAlphaSpeed = -0.6
        trail.particleScale = 0.18
        trail.particleScaleRange = 0.12
        trail.particleColor = NSColor(srgbRed: 1, green: 0.85, blue: 0.5, alpha: 1)
        trail.particleColorBlendFactor = 0.7
        trail.particleBlendMode = .add
        trail.position = CGPoint(x: sw * 0.05, y: sw * 0.12)
        trail.targetNode = self
        team.addChild(trail)

        let teamWidth = sw * 1.02 + dw * 1.95
        let startX = -teamWidth - 20
        let endX = size.width + 20
        let cruise = size.height * 0.84
        let duration: TimeInterval = 10
        team.position = CGPoint(x: startX, y: cruise)
        var y = cruise
        var lastElapsed: CGFloat = 0
        // Skims along the highest snowy surface below the team, so its runners brush every roof it crosses.
        let fly = SKAction.customAction(withDuration: duration) { [weak self] node, elapsed in
            guard let self else { return }
            let dt = max(0.001, elapsed - lastElapsed)
            lastElapsed = elapsed
            let t = elapsed / CGFloat(duration)
            let x = startX + (endX - startX) * t
            var target = cruise + self.size.height * 0.03 * sin(t * .pi * 4)
            for pile in self.ordered where pile.frame.maxY > self.size.height * 0.35 {
                guard pile.frame.maxX >= x, pile.frame.minX <= x + teamWidth * 1.6 + 120 else { continue }
                let lo = max(0, Int((x - pile.frame.minX) / pile.col)), hi = min(pile.count - 1, Int((x + teamWidth * 1.6 + 120 - pile.frame.minX) / pile.col))
                guard lo <= hi else { continue }
                let peak = pile.top + (pile.h[lo...hi].max() ?? 0)
                target = max(target, min(self.size.height - sw * 0.8, peak + sw * 0.04))
            }
            let previous = y
            // Ease toward the target, never climbing or diving faster than a gentle glide.
            let step = (target - y) * min(1, dt * 1.6)
            y += max(-110 * dt, min(110 * dt, step))
            node.position = CGPoint(x: x, y: y)
            let slope = (y - previous) / max(0.001, (endX - startX) * dt / CGFloat(duration))
            node.zRotation = max(-0.35, min(0.35, atan(slope) * 0.6))
            self.sweepPiles(minX: x - 6, maxX: x + teamWidth * 0.6, minY: self.size.height * 0.3, maxY: self.size.height, push: 280)
        }
        let speedX = (endX - startX) / CGFloat(duration)
        team.run(.sequence([.wait(forDuration: .random(in: 3.0...6.0)), .run { [weak self, weak team] in
            guard let self, let team else { return }
            self.dropGift(from: CGPoint(x: team.position.x + sw * 0.25, y: team.position.y + sw * 0.25), vx: speedX * 0.45, size: sw * 0.28)
        }]))
        team.run(.sequence([fly, .run { [weak self] in
            self?.sleighTeam?.removeFromParent()
            self?.sleighTeam = nil
            self?.onSleighFinished?()
        }]))
    }

    /// Knock snow off every pile surface inside the box, throwing it forward.
    private func sweepPiles(minX: CGFloat, maxX: CGFloat, minY: CGFloat, maxY: CGFloat, push: CGFloat) {
        if ProcessInfo.processInfo.environment["LAPA_DEBUG"] != nil, Int(now * 4) % 4 == 0 {
            NSLog("sweep box x %.0f-%.0f y %.0f-%.0f", minX, maxX, minY, maxY)
            for p in ordered { NSLog("  pile %.0f-%.0f top %.0f maxh %.1f vis %d/%d", p.frame.minX, p.frame.maxX, p.top, p.h.max() ?? 0, p.visible.filter { $0 }.count, p.count) }
        }
        for pile in ordered {
            guard pile.frame.maxX >= minX, pile.frame.minX <= maxX else { continue }
            for i in 0..<pile.count where pile.visible[i] && pile.h[i] > 0.5 {
                let x = pile.x(i)
                guard x >= minX, x <= maxX else { continue }
                let top = pile.surface(i)
                guard top >= minY, pile.top <= maxY else { continue }
                let amount = pile.h[i]
                pile.h[i] = 0
                var n = amount / 1.5
                while n > 0 {
                    if n >= 1 || CGFloat.random(in: 0...1) < n {
                        makeFlake(at: CGPoint(x: x, y: top), v: CGVector(dx: push * .random(in: 0.3...0.8), dy: .random(in: 40...160)),
                                  r: .random(in: 1.3...2.5), debris: true, skip: pile, ghostFor: 2.5)
                    }
                    n -= 1
                }
                pile.dirty = true
            }
        }
    }

    /// A present tumbles from the sleigh, lands with a puff of snow, then hands over to a clickable window.
    private func dropGift(from start: CGPoint, vx: CGFloat, size w: CGFloat) {
        let scale = view?.window?.backingScaleFactor ?? 2
        let look = GiftArt.looks.randomElement()!
        let gift = SKNode()
        let box = SKSpriteNode(texture: SKTexture(cgImage: GiftArt.box(look, width: w, scale: scale)), size: CGSize(width: w, height: w * 0.8))
        box.anchorPoint = CGPoint(x: 0.5, y: 0)
        let lid = SKSpriteNode(texture: SKTexture(cgImage: GiftArt.lid(look, width: w * 1.06, scale: scale)), size: CGSize(width: w * 1.06, height: w * 0.53))
        lid.anchorPoint = CGPoint(x: 0.5, y: 0)
        lid.position = CGPoint(x: 0, y: w * 0.76)
        gift.addChild(box)
        gift.addChild(lid)
        gift.position = start
        gift.zPosition = 19
        addChild(gift)

        let ground = screen.visibleFrame.minY - screen.frame.minY + 2
        var velocity = CGVector(dx: vx, dy: 30)
        var last: CGFloat = 0
        let fall = SKAction.customAction(withDuration: 8) { [weak self] node, elapsed in
            guard let self else { return }
            let dt = elapsed - last
            last = elapsed
            velocity.dy -= 300 * dt
            velocity.dx *= (1 - 0.6 * dt)
            var p = node.position
            p.x = min(self.size.width - 70, max(70, p.x + velocity.dx * dt))
            p.y += velocity.dy * dt
            node.zRotation = sin(elapsed * 5) * 0.25 * max(0, 1 - elapsed / 2.5)
            if p.y <= ground {
                p.y = ground
                node.removeAllActions()
                node.zRotation = 0
                for _ in 0..<26 {
                    self.makeFlake(at: CGPoint(x: p.x + .random(in: -w * 0.6...w * 0.6), y: ground + 2),
                                   v: CGVector(dx: .random(in: -90...90), dy: .random(in: 60...190)), r: .random(in: 1.2...2.4), debris: true)
                }
                node.run(.sequence([.wait(forDuration: 0.05), .removeFromParent()]))
                self.onGiftLanded?(p)
            }
            node.position = p
        }
        gift.run(fall)
    }

    /// Flies a new ornament from a global point to a global point on the tree in a sparkly arc.
    func flyOrnament(from a: CGPoint, to b: CGPoint, style: Int, completion: @escaping () -> Void) {
        let scale = view?.window?.backingScaleFactor ?? 2
        let start = CGPoint(x: a.x - screenFrame.minX, y: a.y - screenFrame.minY)
        let end = CGPoint(x: b.x - screenFrame.minX, y: b.y - screenFrame.minY)
        let r: CGFloat = 9
        let node = SKSpriteNode(texture: SKTexture(cgImage: OrnamentArt.image(style, radius: r, scale: scale)), size: OrnamentArt.size(radius: r))
        node.anchorPoint = CGPoint(x: 0.5, y: 1)
        node.position = start
        node.zPosition = 21
        addChild(node)
        let trail = SKEmitterNode()
        trail.particleTexture = texture
        trail.particleBirthRate = 70
        trail.particleLifetime = 0.8
        trail.particleSpeed = 8
        trail.emissionAngleRange = .pi * 2
        trail.particleAlpha = 0.9
        trail.particleAlphaSpeed = -1.1
        trail.particleScale = 0.12
        trail.particleScaleRange = 0.06
        trail.particleColor = NSColor(srgbRed: 1, green: 0.86, blue: 0.5, alpha: 1)
        trail.particleColorBlendFactor = 0.8
        trail.particleBlendMode = .add
        trail.position = CGPoint(x: 0, y: -r * 1.6)
        trail.targetNode = self
        node.addChild(trail)
        let path = CGMutablePath()
        path.move(to: start)
        path.addQuadCurve(to: end, control: CGPoint(x: (start.x + end.x) / 2, y: max(start.y, end.y) + 160))
        node.run(.sequence([.group([.follow(path, asOffset: false, orientToPath: false, duration: 1.4),
                                    .scale(to: 0.85, duration: 1.4)]),
                            .run(completion), .removeFromParent()]))
    }
}

// MARK: - Snowballs and snowmen

final class Snowball {
    let node: SKSpriteNode
    var r: CGFloat
    var p: CGPoint
    var v = CGVector.zero
    var falling = false
    var carried = false
    weak var surface: Pile?
    var surfaceOffset: CGFloat = 0
    weak var below: Snowball?
    var stackOffsetX: CGFloat = 0
    var decor: SKNode?
    var area: CGFloat

    init(node: SKSpriteNode, r: CGFloat, p: CGPoint) {
        self.node = node
        self.r = r
        self.p = p
        area = .pi * r * r
    }
}

extension SnowScene {
    static let ballTexture: SKTexture = {
        let s: CGFloat = 128
        let image = NSImage(size: NSSize(width: s, height: s), flipped: false) { rect in
            let path = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            NSGradient(colors: [.white, NSColor(srgbRed: 0.93, green: 0.96, blue: 0.99, alpha: 1),
                                NSColor(srgbRed: 0.72, green: 0.81, blue: 0.91, alpha: 1)])?
                .draw(in: path, relativeCenterPosition: NSPoint(x: -0.35, y: 0.4))
            NSColor(srgbRed: 0.62, green: 0.74, blue: 0.87, alpha: 0.35).setFill()
            for (x, y, d) in [(30.0, 40.0, 6.0), (78, 30, 5), (90, 70, 4), (50, 88, 4), (64, 56, 3)] as [(CGFloat, CGFloat, CGFloat)] {
                NSBezierPath(ovalIn: CGRect(x: x, y: y, width: d, height: d)).fill()
            }
            return true
        }
        return SKTexture(image: image)
    }()

    private var mouseInScene: CGPoint {
        let g = NSEvent.mouseLocation
        return CGPoint(x: g.x - screenFrameOrigin.x, y: g.y - screenFrameOrigin.y)
    }

    func updateSnowballs(dt: CGFloat) {
        let m = mouseInScene
        let pressed = NSEvent.pressedMouseButtons & 1 != 0
        // Only while the pointer is over a snowball does the snow layer take the click; everywhere else clicks pass through.
        let overBall = carrying != nil || balls.contains { hypot($0.p.x - m.x, $0.p.y - m.y) < $0.r + 6 }
        if let window = view?.window, window.ignoresMouseEvents == overBall {
            window.ignoresMouseEvents = !overBall
            if overBall { NSCursor.openHand.set() } else { NSCursor.arrow.set() }
        }
        if carrying != nil { NSCursor.closedHand.set() }

        // Pick up / drop.
        if pressed && !wasPressed {
            if let b = balls.filter({ hypot($0.p.x - m.x, $0.p.y - m.y) < $0.r + 4 }).max(by: { $0.p.y < $1.p.y }) {
                b.carried = true
                b.falling = false
                b.below = nil
                b.surface = nil
                carrying = b
                rolling = nil
            }
        }
        if !pressed, let c = carrying {
            c.carried = false
            c.falling = true
            c.v = CGVector(dx: (m.x - (rollLast?.x ?? m.x)) / max(dt, 0.001) * 0.3, dy: 0)
            carrying = nil
        }
        if let c = carrying { c.p = m }
        wasPressed = pressed

        // Rolling: move the pointer sideways along a snowy surface, no clicking needed.
        if !pressed, let last = rollLast {
            let dx = m.x - last.x
            let speed = abs(dx) / max(dt, 0.001)
            if abs(dx) > 0.2, speed < 260, let (pile, c) = surfaceUnder(m) {
                var ball = rolling
                if ball == nil || ball!.surface !== pile || abs(ball!.p.x - m.x) > ball!.r + 30 {
                    ball = nil
                    if pile.h[c] > 1.2, balls.count < 14 {
                        let node = SKSpriteNode(texture: SnowScene.ballTexture, size: CGSize(width: 6, height: 6))
                        node.zPosition = 8
                        addChild(node)
                        let b = Snowball(node: node, r: 3, p: CGPoint(x: m.x, y: pile.surface(c) + 3))
                        b.surface = pile
                        balls.append(b)
                        ball = b
                    }
                }
                if let b = ball {
                    b.p.x = min(pile.frame.maxX, max(pile.frame.minX, m.x))
                    b.surfaceOffset = b.p.x - pile.frame.minX
                    // Gather the snow under the ball.
                    if let ci = pile.index(at: b.p.x) {
                        let reach = Int(b.r / pile.col) + 1
                        for k in max(0, ci - reach)...min(pile.count - 1, ci + reach) where pile.h[k] > 0.2 {
                            let take = pile.h[k] * 0.4
                            pile.h[k] -= take
                            b.area += take * pile.col * 1.6
                        }
                        pile.dirty = true
                    }
                    b.r = min(34, sqrt(b.area / .pi))
                    b.node.zRotation -= dx / max(b.r, 1)
                    rolling = b
                }
            } else if speed > 0.5 {
                rolling = nil
            }
        }
        rollLast = m

        // Physics, lowest first so stacks settle bottom-up.
        // The snowy ground line the tree and cat stand on: just above a bottom Dock, else the screen edge.
        let groundY = max(0, screen.visibleFrame.minY - screen.frame.minY) + size.height * 0.02
        for b in balls.sorted(by: { $0.p.y < $1.p.y }) where !b.carried {
            if b.falling {
                let bottom0 = b.p.y - b.r
                b.v.dy -= 700 * dt
                b.v.dx *= (1 - 0.8 * dt)
                b.p.x += b.v.dx * dt
                b.p.y += b.v.dy * dt
                let bottom = b.p.y - b.r
                if let o = balls.first(where: { $0 !== b && !$0.carried && !$0.falling && !isAbove($0, b)
                        && abs($0.p.x - b.p.x) < ($0.r + b.r) * 0.85 && bottom <= $0.p.y + $0.r * 0.8 && b.p.y > $0.p.y }) {
                    b.falling = false
                    b.below = o
                    b.stackOffsetX = max(-o.r * 0.25, min(o.r * 0.25, b.p.x - o.p.x))
                    puff(at: CGPoint(x: b.p.x, y: o.p.y + o.r), size: b.r)
                } else if let (pile, c) = landing(x: b.p.x, from: bottom0, to: bottom) {
                    b.falling = false
                    b.surface = pile
                    b.surfaceOffset = b.p.x - pile.frame.minX
                    puff(at: CGPoint(x: b.p.x, y: pile.surface(c)), size: b.r)
                } else if bottom <= groundY {
                    b.falling = false
                    b.surface = nil
                    b.p.y = groundY + b.r * 0.9
                    puff(at: CGPoint(x: b.p.x, y: groundY), size: b.r)
                }
            } else if let o = b.below {
                b.p = CGPoint(x: o.p.x + b.stackOffsetX, y: o.p.y + o.r * 0.82 + b.r * 0.92)
                if o.carried == false && o.falling { b.falling = true; b.below = nil; b.v = o.v }
            } else if let s = b.surface {
                if !ordered.contains(where: { $0 === s }) {
                    b.falling = true
                    b.surface = nil
                } else {
                    let x = s.frame.minX + b.surfaceOffset
                    if x < s.frame.minX - b.r * 0.4 || x > s.frame.maxX + b.r * 0.4 {
                        b.falling = true
                        b.surface = nil
                    } else if let ci = s.index(at: min(s.frame.maxX, max(s.frame.minX, x))) {
                        b.p = CGPoint(x: x, y: s.surface(ci) + b.r * 0.9)
                    }
                }
            }
        }
        // A ball whose support was picked up falls.
        for b in balls where b.below != nil && b.below!.carried == false && !balls.contains(where: { $0 === b.below }) {
            b.below = nil
            b.falling = true
        }
        for b in balls {
            b.node.position = b.p
            b.node.size = CGSize(width: b.r * 2, height: b.r * 2)
            if b.below != nil || b.decor != nil { b.node.zRotation = 0 }
        }
        updateSnowmen()
    }

    private func isAbove(_ a: Snowball, _ b: Snowball) -> Bool {
        var x = a.below
        while let n = x { if n === b { return true }; x = n.below }
        return false
    }

    private func surfaceUnder(_ m: CGPoint) -> (Pile, Int)? {
        for pile in ordered {
            guard let c = pile.index(at: m.x), pile.visible[c] else { continue }
            let surface = pile.surface(c)
            if m.y >= surface - 6, m.y <= surface + 22 { return (pile, c) }
        }
        return nil
    }

    private func landing(x: CGFloat, from y0: CGFloat, to y1: CGFloat) -> (Pile, Int)? {
        for pile in ordered {
            guard let c = pile.index(at: x), pile.visible[c] else { continue }
            let surface = pile.surface(c)
            if y0 >= surface - 2, y1 <= surface { return (pile, c) }
        }
        return nil
    }

    private func puff(at p: CGPoint, size: CGFloat) {
        for _ in 0..<Int(6 + size) {
            makeSnowPuff(at: p)
        }
    }

    /// Three balls stacked bottom to top become a snowman with a face, scarf, buttons and a hat.
    private func updateSnowmen() {
        for b in balls {
            let isHead = b.below?.below != nil && !balls.contains(where: { $0.below === b })
            if isHead, b.decor == nil, let body = b.below, let base = body.below {
                dress(head: b, body: body, base: base)
                onSnowmanBuilt?()
            } else if !isHead, b.decor != nil, b.decor?.name == "head" {
                b.decor?.removeFromParent(); b.decor = nil
                if let body = b.below { body.decor?.removeFromParent(); body.decor = nil }
            }
        }
    }

    private func dress(head: Snowball, body: Snowball, base: Snowball) {
        let r = head.r
        let face = SKNode()
        face.name = "head"
        let coal = NSColor(srgbRed: 0.12, green: 0.12, blue: 0.11, alpha: 1)
        for sx in [-0.32, 0.22] as [CGFloat] {
            let eye = SKShapeNode(circleOfRadius: max(1.2, r * 0.1))
            eye.fillColor = coal; eye.strokeColor = .clear
            eye.position = CGPoint(x: r * sx, y: r * 0.18)
            face.addChild(eye)
        }
        let nose = CGMutablePath()
        nose.move(to: CGPoint(x: -r * 0.04, y: r * 0.06)); nose.addLine(to: CGPoint(x: r * 0.62, y: -r * 0.04)); nose.addLine(to: CGPoint(x: -r * 0.04, y: -r * 0.12)); nose.closeSubpath()
        let carrot = SKShapeNode(path: nose)
        carrot.fillColor = NSColor(srgbRed: 0.93, green: 0.52, blue: 0.18, alpha: 1); carrot.strokeColor = .clear
        face.addChild(carrot)
        for k in 0..<5 {
            let a = CGFloat.pi * (1.2 + CGFloat(k) * 0.15)
            let dot = SKShapeNode(circleOfRadius: max(0.8, r * 0.06))
            dot.fillColor = coal; dot.strokeColor = .clear
            dot.position = CGPoint(x: cos(a) * r * 0.5 + r * 0.05, y: sin(a) * r * 0.5 + r * 0.02)
            face.addChild(dot)
        }
        // Wine knitted hat with a cream pompom.
        let hat = CGMutablePath()
        hat.move(to: CGPoint(x: -r * 0.85, y: r * 0.5)); hat.addQuadCurve(to: CGPoint(x: r * 0.85, y: r * 0.5), control: CGPoint(x: 0, y: r * 1.6)); hat.closeSubpath()
        let hatNode = SKShapeNode(path: hat)
        hatNode.fillColor = NSColor(srgbRed: 0.64, green: 0.18, blue: 0.18, alpha: 1); hatNode.strokeColor = .clear
        face.addChild(hatNode)
        let brim = SKShapeNode(rectOf: CGSize(width: r * 1.8, height: r * 0.28), cornerRadius: r * 0.12)
        brim.fillColor = NSColor(srgbRed: 0.98, green: 0.93, blue: 0.85, alpha: 1); brim.strokeColor = .clear
        brim.position = CGPoint(x: 0, y: r * 0.52)
        face.addChild(brim)
        let pom = SKShapeNode(circleOfRadius: r * 0.2)
        pom.fillColor = brim.fillColor; pom.strokeColor = .clear
        pom.position = CGPoint(x: 0, y: r * 1.12)
        face.addChild(pom)
        // Red scarf at the neck.
        let scarf = SKShapeNode(rectOf: CGSize(width: r * 1.7, height: r * 0.3), cornerRadius: r * 0.14)
        scarf.fillColor = NSColor(srgbRed: 0.8, green: 0.22, blue: 0.2, alpha: 1); scarf.strokeColor = .clear
        scarf.position = CGPoint(x: 0, y: -r * 0.88)
        face.addChild(scarf)
        let tail = SKShapeNode(rectOf: CGSize(width: r * 0.32, height: r * 0.8), cornerRadius: r * 0.1)
        tail.fillColor = scarf.fillColor; tail.strokeColor = .clear
        tail.position = CGPoint(x: r * 0.45, y: -r * 1.25)
        tail.zRotation = -0.25
        face.addChild(tail)
        head.node.addChild(face)
        head.decor = face

        let br = body.r
        let torso = SKNode()
        torso.name = "body"
        for k in 0..<3 {
            let b = SKShapeNode(circleOfRadius: max(1, br * 0.08))
            b.fillColor = coal; b.strokeColor = .clear
            b.position = CGPoint(x: br * 0.05, y: br * (0.35 - CGFloat(k) * 0.32))
            torso.addChild(b)
        }
        for sign in [CGFloat(-1), 1] {
            let arm = CGMutablePath()
            arm.move(to: CGPoint(x: sign * br * 0.85, y: br * 0.2))
            arm.addLine(to: CGPoint(x: sign * br * 1.75, y: br * 0.75))
            arm.move(to: CGPoint(x: sign * br * 1.45, y: br * 0.58))
            arm.addLine(to: CGPoint(x: sign * br * 1.55, y: br * 0.95))
            let stick = SKShapeNode(path: arm)
            stick.strokeColor = NSColor(srgbRed: 0.42, green: 0.27, blue: 0.14, alpha: 1)
            stick.lineWidth = max(1.2, br * 0.07); stick.lineCap = .round
            torso.addChild(stick)
        }
        body.node.addChild(torso)
        body.decor = torso
        for _ in 0..<24 { makeSnowPuff(at: CGPoint(x: head.p.x, y: head.p.y + r), sparkle: true) }
    }

    /// Builds a snowman on the ground (menu: "Kardan adam yap"), ball by ball.
    func buildSnowman(atX x: CGFloat) {
        let groundY = max(0, screen.visibleFrame.minY - screen.frame.minY) + size.height * 0.02
        var below: Snowball?
        var y = groundY
        for (k, r) in [CGFloat(30), 22, 15].enumerated() {
            let node = SKSpriteNode(texture: SnowScene.ballTexture, size: CGSize(width: r * 2, height: r * 2))
            node.zPosition = 8
            node.setScale(0.01)
            addChild(node)
            let b = Snowball(node: node, r: r, p: CGPoint(x: x, y: y + r * 0.9))
            if let o = below { b.below = o; b.stackOffsetX = CGFloat.random(in: -2...2) }
            y = b.p.y + r * 0.82
            balls.append(b)
            node.run(.sequence([.wait(forDuration: Double(k) * 0.35), .scale(to: 1, duration: 0.3)]))
            puff(at: CGPoint(x: x, y: b.p.y - r), size: r * 0.6)
            below = b
        }
    }
}
