import AppKit
import SpriteKit

/// The decorated tree in the bottom-right corner: a painted bitmap plus twinkling lights and a breathing star glow.
final class TreeScene: SKScene {
    private let art: TreeArt
    private let backingScale: CGFloat

    init(size: CGSize, backingScale: CGFloat) {
        art = TreeArt(size: size, scale: backingScale)
        self.backingScale = backingScale
        super.init(size: size)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        let image = art.render()
        let tree = SKSpriteNode(texture: SKTexture(cgImage: image), size: size)
        tree.anchorPoint = .zero
        tree.position = .zero
        tree.zPosition = 0
        addChild(tree)

        let glowTexture = TreeScene.glowTexture()
        let unit = size.height / 100
        for p in art.lights {
            let glow = SKSpriteNode(texture: glowTexture, size: CGSize(width: unit * 3.4, height: unit * 3.4))
            glow.position = p
            glow.zPosition = 2
            glow.blendMode = .add
            glow.colorBlendFactor = 1
            glow.color = NSColor(srgbRed: 1.0, green: 0.78, blue: 0.42, alpha: 1)
            addChild(glow)
            let bulb = SKShapeNode(circleOfRadius: unit * 0.38)
            bulb.fillColor = NSColor(srgbRed: 1.0, green: 0.93, blue: 0.72, alpha: 1)
            bulb.strokeColor = .clear
            bulb.position = p
            bulb.zPosition = 3
            addChild(bulb)

            let low = CGFloat.random(in: 0.2...0.5)
            let d = Double.random(in: 1.6...3.2)
            let twinkle = SKAction.sequence([
                .wait(forDuration: .random(in: 0...2.5)),
                .repeatForever(.sequence([.fadeAlpha(to: low, duration: d), .fadeAlpha(to: 1, duration: d)]))
            ])
            glow.run(twinkle)
            bulb.run(twinkle)
        }

        let starGlow = SKSpriteNode(texture: glowTexture, size: CGSize(width: art.starRadius * 5, height: art.starRadius * 5))
        starGlow.position = art.starCenter
        starGlow.zPosition = 4
        starGlow.blendMode = .add
        starGlow.colorBlendFactor = 1
        starGlow.color = NSColor(srgbRed: 1.0, green: 0.82, blue: 0.45, alpha: 1)
        starGlow.alpha = 0.55
        addChild(starGlow)
        starGlow.run(.repeatForever(.sequence([
            .group([.scale(to: 1.18, duration: 1.6), .fadeAlpha(to: 0.75, duration: 1.6)]),
            .group([.scale(to: 0.9, duration: 1.6), .fadeAlpha(to: 0.45, duration: 1.6)])
        ])))

        addCat()
        restoreOrnaments()
        addLowOrnaments()
        watchForIdle()
    }

    private func addCat() {
        let frame = art.catFrame
        let cw = frame.width
        let body = SKSpriteNode(texture: SKTexture(cgImage: CatArt.body(width: cw, scale: backingScale)),
                                size: CGSize(width: cw, height: cw * CatArt.aspect))
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        body.position = CGPoint(x: frame.midX, y: frame.minY)
        body.zPosition = 10
        addChild(body)
        catBody = body
        let breathe = SKAction.sequence([.scaleY(to: 1.028, duration: 1.9), .scaleY(to: 1.0, duration: 1.9)])
        breathe.timingMode = .easeInEaseOut
        body.run(.repeatForever(breathe))

        let tipSize = CGSize(width: CatArt.tipSize.width * cw, height: CatArt.tipSize.height * cw)
        let tip = SKSpriteNode(texture: SKTexture(cgImage: CatArt.tailTip(width: cw, scale: backingScale)), size: tipSize)
        tip.anchorPoint = CGPoint(x: 0.05, y: 0.5)
        tip.position = CGPoint(x: frame.minX + CatArt.tailPivot.x * cw, y: frame.minY + CatArt.tailPivot.y * cw)
        tip.zPosition = 11
        addChild(tip)
        catTip = tip
        let flick = SKAction.sequence([
            .wait(forDuration: 5, withRange: 4),
            .rotate(toAngle: 0.5, duration: 0.22, shortestUnitArc: true),
            .rotate(toAngle: 0.05, duration: 0.3, shortestUnitArc: true),
            .rotate(toAngle: 0.3, duration: 0.2, shortestUnitArc: true),
            .rotate(toAngle: 0, duration: 0.4, shortestUnitArc: true)
        ])
        tip.run(.repeatForever(flick))

        // Head: a bobbing container (breathing) holding the sprite that reacts.
        let headSize = CGSize(width: CatArt.headRect.width * cw, height: CatArt.headRect.height * cw)
        sleepyFace = SKTexture(cgImage: CatArt.head(width: cw, scale: backingScale, eyesOpen: false))
        awakeFace = SKTexture(cgImage: CatArt.head(width: cw, scale: backingScale, eyesOpen: true))
        let bob = SKNode()
        bob.position = CGPoint(x: frame.minX + CatArt.neck.x * cw, y: frame.minY + CatArt.neck.y * cw)
        bob.zPosition = 12
        addChild(bob)
        catBob = bob
        let headBob = SKAction.sequence([.moveBy(x: 0, y: cw * 0.006, duration: 1.9), .moveBy(x: 0, y: -cw * 0.006, duration: 1.9)])
        headBob.timingMode = .easeInEaseOut
        bob.run(.repeatForever(headBob))
        let head = SKSpriteNode(texture: sleepyFace, size: headSize)
        head.anchorPoint = CGPoint(x: (CatArt.neck.x - CatArt.headRect.minX) / CatArt.headRect.width,
                                   y: (CatArt.neck.y - CatArt.headRect.minY) / CatArt.headRect.height)
        bob.addChild(head)
        catHead = head
        catWidth = cw
        startWatchingPointer()
    }

    // MARK: Cat reaction

    private var catHead: SKSpriteNode?
    private var catWidth: CGFloat = 0
    private var sleepyFace: SKTexture?
    private var awakeFace: SKTexture?
    private var catBusy = false
    private var catRestUntil: TimeInterval = 0

    /// Polls the pointer ~12 times a second; hovering anywhere over the cat (or its cushion) wakes it.
    private func startWatchingPointer() {
        let check = SKAction.run { [weak self] in self?.checkPointer() }
        run(.repeatForever(.sequence([check, .wait(forDuration: 0.08)])), withKey: "pointer")
    }

    private func checkPointer() {
        guard let head = catHead, !catBusy, CACurrentMediaTime() > catRestUntil, let window = view?.window else { return }
        let mouse = NSEvent.mouseLocation
        let local = CGPoint(x: mouse.x - window.frame.minX, y: mouse.y - window.frame.minY)
        let f = art.catFrame
        let zone = CGRect(x: f.minX - 10, y: f.minY - catWidth * 0.12, width: f.width + 20, height: f.width * CatArt.aspect + catWidth * 0.2)
        guard zone.contains(local) else { return }
        wakeCat(head)
    }

    /// Wake the cat from outside (e.g. when a snowman is finished).
    func wakeUp() {
        guard let head = catHead, !catBusy else { return }
        wakeCat(head)
    }

    /// Ear twitch, lift the head, open the eyes, blink, then settle back to sleep.
    private func wakeCat(_ head: SKSpriteNode) {
        guard let sleepy = sleepyFace, let awake = awakeFace else { return }
        catBusy = true
        let lift = SKAction.group([.rotate(toAngle: 0.2, duration: 0.45, shortestUnitArc: true),
                                   .moveBy(x: -catWidth * 0.01, y: catWidth * 0.035, duration: 0.45)])
        lift.timingMode = .easeOut
        let settle = SKAction.group([.rotate(toAngle: 0, duration: 0.8, shortestUnitArc: true),
                                     .moveBy(x: catWidth * 0.01, y: -catWidth * 0.035, duration: 0.8)])
        settle.timingMode = .easeInEaseOut
        head.run(.sequence([
            .rotate(toAngle: 0.05, duration: 0.07, shortestUnitArc: true),
            .rotate(toAngle: -0.03, duration: 0.07, shortestUnitArc: true),
            .rotate(toAngle: 0, duration: 0.07, shortestUnitArc: true),
            .wait(forDuration: 0.25),
            lift,
            .setTexture(awake),
            .wait(forDuration: 1.1),
            .setTexture(sleepy), .wait(forDuration: 0.12), .setTexture(awake),
            .wait(forDuration: 1.0),
            .setTexture(sleepy),
            settle
        ])) { [weak self] in
            self?.catBusy = false
            self?.catRestUntil = CACurrentMediaTime() + 3
        }
    }


    private func addSteam() {
        let h = size.width * 0.04
        let start = art.mugTop
        let puff = SKAction.run { [weak self] in
            guard let self else { return }
            let path = CGMutablePath()
            path.move(to: .zero)
            path.addCurve(to: CGPoint(x: 0, y: h), control1: CGPoint(x: h * 0.25, y: h * 0.33), control2: CGPoint(x: -h * 0.25, y: h * 0.66))
            let wisp = SKShapeNode(path: path)
            wisp.strokeColor = NSColor.white
            wisp.lineWidth = max(1.2, h * 0.07)
            wisp.lineCap = .round
            wisp.alpha = 0
            wisp.position = CGPoint(x: start.x + .random(in: -h * 0.15...h * 0.15), y: start.y + h * 0.1)
            wisp.zPosition = 12
            self.addChild(wisp)
            wisp.run(.sequence([
                .group([
                    .moveBy(x: .random(in: -h * 0.2...h * 0.2), y: h * 1.1, duration: 2.8),
                    .sequence([.fadeAlpha(to: 0.4, duration: 0.7), .fadeOut(withDuration: 2.1)])
                ]),
                .removeFromParent()
            ]))
        }
        run(.repeatForever(.sequence([puff, .wait(forDuration: 1.0, withRange: 0.6)])))
    }

    static func glowTexture() -> SKTexture {
        let s: CGFloat = 64
        let image = NSImage(size: NSSize(width: s, height: s), flipped: false) { rect in
            let g = NSGradient(colors: [NSColor.white, NSColor.white.withAlphaComponent(0.35), NSColor.white.withAlphaComponent(0)],
                               atLocations: [0, 0.25, 1], colorSpace: .sRGB)
            g?.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
            return true
        }
        return SKTexture(image: image)
    }

    // MARK: Collected ornaments

    private static let savedKey = "collectedOrnaments"
    private var collected: [CGPoint] = []

    /// Where the next collected ornament should hang, in this scene's coordinates.
    func nextOrnamentSpot() -> CGPoint { art.freeSpot(avoiding: collected) }

    func hangOrnament(at spot: CGPoint, style: Int, animated: Bool) {
        let r = size.height * 0.016
        let node = SKSpriteNode(texture: SKTexture(cgImage: OrnamentArt.image(style, radius: r, scale: backingScale)),
                                size: OrnamentArt.size(radius: r))
        node.anchorPoint = CGPoint(x: 0.5, y: 1)
        node.position = spot
        node.zPosition = 5
        addChild(node)
        collected.append(spot)
        let sway = SKAction.sequence([.rotate(toAngle: 0.05, duration: 1.6), .rotate(toAngle: -0.05, duration: 1.6)])
        sway.timingMode = .easeInEaseOut
        if animated {
            node.zRotation = 0.5
            node.run(.sequence([.rotate(toAngle: -0.3, duration: 0.25), .rotate(toAngle: 0.15, duration: 0.25),
                                .rotate(toAngle: 0, duration: 0.3), .repeatForever(sway)]))
            for _ in 0..<14 {
                let spark = SKShapeNode(circleOfRadius: .random(in: 0.8...1.8))
                spark.fillColor = NSColor(srgbRed: 1, green: 0.87, blue: 0.55, alpha: 1)
                spark.strokeColor = .clear
                spark.blendMode = .add
                spark.position = CGPoint(x: spot.x, y: spot.y - r * 1.5)
                spark.zPosition = 6
                addChild(spark)
                let a = CGFloat.random(in: 0...(2 * .pi)), d = CGFloat.random(in: r...r * 3.5)
                spark.run(.sequence([.group([.moveBy(x: cos(a) * d, y: sin(a) * d, duration: 0.6), .fadeOut(withDuration: 0.6)]), .removeFromParent()]))
            }
            var saved = UserDefaults.standard.array(forKey: TreeScene.savedKey) as? [[Double]] ?? []
            saved.append([Double(spot.x / size.width), Double(spot.y / size.height), Double(style)])
            // Keep the tree pretty: at most 20 collected ornaments, the oldest one makes room.
            if saved.count > 20 { saved.removeFirst(saved.count - 20) }
            UserDefaults.standard.set(saved, forKey: TreeScene.savedKey)
        } else {
            node.run(.repeatForever(sway))
        }
    }

    private func restoreOrnaments() {
        let saved = UserDefaults.standard.array(forKey: TreeScene.savedKey) as? [[Double]] ?? []
        for item in saved.suffix(20) where item.count == 3 {
            hangOrnament(at: CGPoint(x: CGFloat(item[0]) * size.width, y: CGFloat(item[1]) * size.height),
                         style: Int(item[2]), animated: false)
        }
    }

    // MARK: Cat mischief — knocks an ornament off the tree

    private var catBody: SKSpriteNode?
    private var catTip: SKSpriteNode?
    private var catBob: SKNode?
    private var lowOrnaments: [SKSpriteNode] = []
    private var lastMischief: TimeInterval = 0

    /// Ground line in this scene where the cat walks and ornaments land.
    private var floorY: CGFloat { art.treeBase - art.treeHeight * 0.075 }

    /// A few ornaments on the lowest branches, within the cat's reach.
    private func addLowOrnaments() {
        let r = size.height * 0.017
        let base = art.treeBase, th = art.treeHeight
        for (k, t) in [CGFloat(0.12), 0.2, 0.28].enumerated() {
            let y = base + th * t
            let hw = art.treeHalfWidth(at: y)
            let x = art.treeCenterX - hw * (0.55 + CGFloat(k) * 0.08)
            let style = [3, 71, 11][k] // gold bauble, glass heart, gold bell
            let node = SKSpriteNode(texture: SKTexture(cgImage: OrnamentArt.image(style, radius: r, scale: backingScale)),
                                    size: OrnamentArt.size(radius: r))
            node.anchorPoint = CGPoint(x: 0.5, y: 1)
            node.position = CGPoint(x: x, y: y + r * 0.6)
            node.zPosition = 5
            let sway = SKAction.sequence([.rotate(toAngle: 0.06, duration: 1.4), .rotate(toAngle: -0.06, duration: 1.4)])
            sway.timingMode = .easeInEaseOut
            node.run(.repeatForever(sway), withKey: "sway")
            addChild(node)
            lowOrnaments.append(node)
        }
    }

    /// After two minutes without any input, the cat gets up to mischief (at most every 10 minutes).
    private func watchForIdle() {
        let check = SKAction.run { [weak self] in
            guard let self else { return }
            let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
            if idle > 120, CACurrentMediaTime() - self.lastMischief > 600 { self.causeMischief() }
        }
        run(.repeatForever(.sequence([.wait(forDuration: 5), check])), withKey: "idle")
    }

    func causeMischief() {
        guard !catBusy, let body = catBody, let tip = catTip, let bob = catBob,
              let target = lowOrnaments.first(where: { $0.parent != nil && $0.action(forKey: "sway") != nil }) else { return }
        catBusy = true
        lastMischief = CACurrentMediaTime()
        let cw = catWidth * 0.78
        let standSize = CGSize(width: cw, height: cw * CatArt.standAspect)
        let walk = (0..<2).map { SKTexture(cgImage: CatArt.standing(width: cw, scale: backingScale, pose: $0)) }
        let swat = SKTexture(cgImage: CatArt.standing(width: cw, scale: backingScale, pose: 2))
        let cat = SKSpriteNode(texture: walk[0], size: standSize)
        cat.anchorPoint = CGPoint(x: 0.5, y: 0)
        let home = CGPoint(x: art.catFrame.midX, y: art.catFrame.minY)
        cat.position = home
        cat.zPosition = 13
        cat.alpha = 0
        addChild(cat)

        // Paw reaches the ornament from the left: stand so the raised paw (right edge) is under it.
        let spot = CGPoint(x: target.position.x - cw * 0.47, y: floorY)
        let distance = abs(spot.x - home.x)
        let stepping = SKAction.repeatForever(.animate(with: walk, timePerFrame: 0.16))

        let wakeUp = SKAction.run { [weak self] in
            body.run(.fadeOut(withDuration: 0.25)); tip.run(.fadeOut(withDuration: 0.25)); bob.run(.fadeOut(withDuration: 0.25))
            self?.catHead?.texture = self?.awakeFace
        }
        let stretch = SKAction.sequence([.group([.fadeIn(withDuration: 0.25), .scaleX(to: 1.12, duration: 0.5), .scaleY(to: 0.9, duration: 0.5)]),
                                         .group([.scaleX(to: 1, duration: 0.35), .scaleY(to: 1, duration: 0.35)])])
        let hopDown = SKAction.group([.moveTo(x: home.x + cw * 0.3, duration: 0.35),
                                      .sequence([.moveBy(x: 0, y: cw * 0.15, duration: 0.15), .moveTo(y: floorY, duration: 0.2)])])
        let walkOver = SKAction.group([.moveTo(x: spot.x, duration: max(0.6, Double(distance / 55))),
                                       .sequence([.run { cat.run(stepping, withKey: "walk") }])])
        let stopWalking = SKAction.run { cat.removeAction(forKey: "walk"); cat.texture = walk[0] }
        let wiggle = SKAction.repeat(.sequence([.moveBy(x: -1.5, y: 0, duration: 0.07), .moveBy(x: 1.5, y: 0, duration: 0.07)]), count: 5)
        let bat = SKAction.sequence([.setTexture(swat), .wait(forDuration: 0.18), .setTexture(walk[0]), .wait(forDuration: 0.22)])
        let knock = SKAction.run { [weak self] in self?.dropOrnament(target, awayFrom: spot.x) }

        cat.run(.sequence([
            .wait(forDuration: 0.6), wakeUp, stretch, hopDown,
            walkOver, stopWalking, .wait(forDuration: 0.5),
            wiggle, bat, .run { target.run(.sequence([.rotate(toAngle: 0.5, duration: 0.12), .rotate(toAngle: -0.2, duration: 0.2)])) },
            bat, knock, .wait(forDuration: 1.4),
            // Look back innocently, then go home.
            .scaleX(to: -1, duration: 0.15), .wait(forDuration: 0.4),
            .run { cat.run(stepping, withKey: "walk") },
            .moveTo(x: home.x + cw * 0.3, duration: max(0.6, Double(distance / 55))),
            stopWalking,
            .group([.moveTo(x: home.x, duration: 0.3), .sequence([.moveBy(x: 0, y: cw * 0.2, duration: 0.15), .moveTo(y: home.y, duration: 0.15)])]),
            .fadeOut(withDuration: 0.3),
            .run { [weak self] in
                body.run(.fadeIn(withDuration: 0.3)); tip.run(.fadeIn(withDuration: 0.3)); bob.run(.fadeIn(withDuration: 0.3))
                self?.catHead?.texture = self?.sleepyFace
                self?.catBusy = false
                self?.catRestUntil = CACurrentMediaTime() + 4
            },
            .removeFromParent()
        ]))
    }

    /// The ornament snaps off, falls, bounces once and rolls to a stop on the snow.
    private func dropOrnament(_ node: SKSpriteNode, awayFrom x: CGFloat) {
        node.removeAction(forKey: "sway")
        let dir: CGFloat = node.position.x >= x ? 1 : -1
        for _ in 0..<10 {
            let spark = SKShapeNode(circleOfRadius: .random(in: 0.8...1.6))
            spark.fillColor = NSColor(srgbRed: 1, green: 0.87, blue: 0.55, alpha: 1)
            spark.strokeColor = .clear
            spark.blendMode = .add
            spark.position = CGPoint(x: node.position.x, y: node.position.y - node.size.height * 0.6)
            spark.zPosition = 6
            addChild(spark)
            let a = CGFloat.random(in: 0...(2 * .pi))
            spark.run(.sequence([.group([.moveBy(x: cos(a) * 14, y: sin(a) * 14, duration: 0.5), .fadeOut(withDuration: 0.5)]), .removeFromParent()]))
        }
        // Fall with the ball (not the thread) landing on the floor.
        let landY = floorY + node.size.height * 0.62
        let fallTime = 0.45
        node.zPosition = 14
        node.run(.sequence([
            .group([.moveTo(y: landY, duration: fallTime), .moveBy(x: dir * 12, y: 0, duration: fallTime), .rotate(byAngle: -dir * 1.4, duration: fallTime)]),
            .group([.moveBy(x: dir * 10, y: 0, duration: 0.3), .sequence([.moveBy(x: 0, y: 9, duration: 0.15), .moveBy(x: 0, y: -9, duration: 0.15)])]),
            .group([.moveBy(x: dir * 26, y: 0, duration: 0.9), .rotate(byAngle: -dir * 2.4, duration: 0.9)])
        ]))
        node.run(.sequence([.wait(forDuration: 0.45)])) { }
    }
}
