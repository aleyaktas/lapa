import AppKit
import Carbon
import SpriteKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var treeWindow: NSWindow!
    private var treeScene: TreeScene!
    private var gifts: [GiftWindow] = []
    private let touchBar = TouchBarSnow()
    private var scene: SnowScene!
    private var statusItem: NSStatusItem!
    private var intensityItems: [NSMenuItem] = []
    private var pauseItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let screen = NSScreen.screens[0]
        window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.setFrame(screen.frame, display: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        let view = PassThroughSKView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.allowsTransparency = true
        view.preferredFramesPerSecond = 60
        scene = SnowScene(size: screen.frame.size, screen: screen)
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        window.contentView = view
        window.orderFrontRegardless()

        setupTree(on: screen)
        scene.onGiftLanded = { [weak self] p in
            guard let self, self.gifts.count < 3 else { return }
            let global = CGPoint(x: p.x + screen.frame.minX, y: p.y + screen.frame.minY)
            let gift = GiftWindow(bottomCenter: global, scale: screen.backingScaleFactor, onOrnament: { [weak self] from, style in
                guard let self else { return }
                let spot = self.treeScene.nextOrnamentSpot()
                let target = CGPoint(x: self.treeWindow.frame.minX + spot.x, y: self.treeWindow.frame.minY + spot.y)
                self.scene.flyOrnament(from: from, to: target, style: style) { [weak self] in
                    self?.treeScene.hangOrnament(at: spot, style: style, animated: true)
                }
            }) { [weak self] done in
                self?.gifts.removeAll { $0 === done }
            }
            gift.orderFrontRegardless()
            self.gifts.append(gift)
        }
        setupMenu()
        touchBar.install()
        // ⌃⌥ shortcuts work everywhere, menu closed — handy while filming.
        HotKeys.register(kVK_ANSI_K, id: 1) { [weak self] in self?.callSleigh() }
        HotKeys.register(kVK_ANSI_J, id: 2) { [weak self] in self?.catMischief() }
        HotKeys.register(kVK_ANSI_M, id: 3) { [weak self] in self?.makeSnowman() }
        HotKeys.register(kVK_ANSI_R, id: 4) { [weak self] in self?.showWind() }
        HotKeys.register(kVK_ANSI_C, id: 5) { [weak self] in self?.clearSnow() }
        scene.onSleighFinished = { [weak self] in self?.touchBar.scene?.runSleigh() }
        scene.onSnowmanBuilt = { [weak self] in self?.treeScene.wakeUp() }
        scene.onFlakeLeftBottom = { [weak self] x, vx, r in self?.touchBar.scene?.receive(xFraction: x, vx: vx, r: r) }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("app.lapa.sleigh"), object: nil, queue: .main) { [weak self] _ in
            self?.scene.launchSleigh()
        }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("app.lapa.cat"), object: nil, queue: .main) { [weak self] _ in
            self?.treeScene.causeMischief()
        }
        // Keep an installed Lapa wallpaper in step with the current artwork.
        if let current = NSWorkspace.shared.desktopImageURL(for: screen), current.path.contains("/Lapa/") {
            installWallpaper()
        }
    }

    /// The tree sits on the desktop layer: behind every app window, above the wallpaper.
    private func setupTree(on screen: NSScreen) {
        let height = screen.frame.height * 0.56
        let size = CGSize(width: height * 1.2, height: height)
        // Sit on top of a bottom Dock so it never hides the cat; visibleFrame excludes it when it's always shown.
        let origin = CGPoint(x: screen.frame.maxX - size.width + height * 0.01, y: screen.visibleFrame.minY - 2)
        treeWindow = NSWindow(contentRect: CGRect(origin: origin, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        treeWindow.isOpaque = false
        treeWindow.backgroundColor = .clear
        treeWindow.hasShadow = false
        treeWindow.ignoresMouseEvents = true
        treeWindow.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        treeWindow.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let view = SKView(frame: CGRect(origin: .zero, size: size))
        view.allowsTransparency = true
        view.preferredFramesPerSecond = 30
        let tree = TreeScene(size: size, backingScale: screen.backingScaleFactor)
        tree.scaleMode = .resizeFill
        view.presentScene(tree)
        treeScene = tree
        treeWindow.contentView = view
        treeWindow.orderFrontRegardless()
    }

    private func setupMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // A bigger snowflake so it doesn't get confused with other menu bar icons.
        statusItem.button?.attributedTitle = NSAttributedString(string: "❄︎", attributes: [
            .font: NSFont.systemFont(ofSize: 19, weight: .bold),
            .baselineOffset: -1.5
        ])
        let menu = NSMenu()
        let header = NSMenuItem(title: "Lapa", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())
        for (title, value) in [("Hafif kar", 0.5), ("Lapa lapa", 1.0), ("Tipi", 2.2)] {
            let item = NSMenuItem(title: title, action: #selector(setIntensity(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = value
            item.state = value == 0.5 ? .on : .off
            intensityItems.append(item)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let wallpaper = NSMenuItem(title: "Kış duvar kağıdını kur", action: #selector(installWallpaper), keyEquivalent: "")
        wallpaper.target = self
        menu.addItem(wallpaper)
        let restore = NSMenuItem(title: "Eski duvar kağıdıma dön", action: #selector(restoreWallpaper), keyEquivalent: "")
        restore.target = self
        menu.addItem(restore)
        menu.addItem(.separator())
        let windItem = NSMenuItem(title: "Rüzgâr…   ⌃⌥R", action: #selector(showWind), keyEquivalent: "")
        windItem.target = self
        menu.addItem(windItem)
        let snowman = NSMenuItem(title: "Kardan adam yap   ⌃⌥M", action: #selector(makeSnowman), keyEquivalent: "")
        snowman.target = self
        menu.addItem(snowman)
        let mischief = NSMenuItem(title: "Kedi yaramazlık yapsın   ⌃⌥J", action: #selector(catMischief), keyEquivalent: "")
        mischief.target = self
        menu.addItem(mischief)
        let sleigh = NSMenuItem(title: "Kızağı çağır   ⌃⌥K", action: #selector(callSleigh), keyEquivalent: "")
        sleigh.target = self
        menu.addItem(sleigh)
        menu.addItem(.separator())
        let clear = NSMenuItem(title: "Karı temizle   ⌃⌥C", action: #selector(clearSnow), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
        pauseItem = NSMenuItem(title: "Duraklat", action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Çıkış", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        statusItem.menu = menu
    }

    @objc private func setIntensity(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        scene.intensity = value
        intensityItems.forEach { $0.state = $0 === sender ? .on : .off }
    }

    @objc private func clearSnow() { scene.clearSnow() }

    @objc private func callSleigh() { scene.launchSleigh() }

    @objc private func catMischief() { treeScene.causeMischief() }

    @objc private func makeSnowman() {
        // Just left of the cat's cushion, standing on the same snowy ground.
        scene.buildSnowman(atX: treeWindow.frame.minX - (NSScreen.screens[0].frame.minX) + treeWindow.frame.width * 0.06)
    }

    private var windPanel: WindPanel?

    @objc private func showWind() {
        if windPanel == nil {
            windPanel = WindPanel { [weak self] v in self?.scene.wind = v }
            windPanel?.sync(scene.wind)
            if let screen = NSScreen.screens.first {
                windPanel?.setFrameOrigin(CGPoint(x: screen.visibleFrame.maxX - 196 - 360, y: screen.visibleFrame.maxY - 236 - 24))
            }
        }
        windPanel?.orderFrontRegardless()
    }

    private let previousWallpaperKey = "previousWallpaperURL"

    @objc private func installWallpaper() {
        let screen = NSScreen.screens[0]
        let defaults = UserDefaults.standard
        if let current = NSWorkspace.shared.desktopImageURL(for: screen), !current.path.contains("/Lapa/"),
           defaults.string(forKey: previousWallpaperKey) == nil {
            defaults.set(current.absoluteString, forKey: previousWallpaperKey)
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        // A fresh file name each time so macOS doesn't keep showing a cached copy.
        let url = support.appendingPathComponent("Lapa/kis-\(Int(Date().timeIntervalSince1970)).png")
        let pixels = CGSize(width: screen.frame.width * screen.backingScaleFactor, height: screen.frame.height * screen.backingScaleFactor)
        do {
            try WallpaperArt(size: pixels).write(to: url)
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
            let folder = url.deletingLastPathComponent()
            for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            where old.lastPathComponent.hasPrefix("kis-") && old != url {
                try? FileManager.default.removeItem(at: old)
            }
        } catch {
            NSSound.beep()
        }
    }

    @objc private func restoreWallpaper() {
        guard let string = UserDefaults.standard.string(forKey: previousWallpaperKey), let url = URL(string: string) else {
            NSSound.beep()
            return
        }
        try? NSWorkspace.shared.setDesktopImageURL(url, for: NSScreen.screens[0], options: [:])
    }

    @objc private func togglePause() {
        scene.isPaused.toggle()
        pauseItem.title = scene.isPaused ? "Devam et" : "Duraklat"
    }
}

// Development helper: `Lapa --render-wallpaper out.png` writes the wallpaper at 1680x1050 and exits.
if let i = CommandLine.arguments.firstIndex(of: "--render-wallpaper"), i + 1 < CommandLine.arguments.count {
    try? WallpaperArt(size: CGSize(width: 1680, height: 1050)).write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Development helper: `Lapa --render-sleigh out.png` writes the sleigh team (both leg poses) and exits.
if let i = CommandLine.arguments.firstIndex(of: "--render-sleigh"), i + 1 < CommandLine.arguments.count {
    let size = CGSize(width: 900, height: 360)
    let ctx = CGContext(data: nil, width: 900, height: 360, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0.09, green: 0.37, blue: 0.65, alpha: 1))
    ctx.fill(CGRect(origin: .zero, size: size))
    for (row, pose) in [(0, 0), (1, 1)] {
        let y = CGFloat(200 - row * 180)
        ctx.draw(SleighArt.sleigh(width: 200, scale: 1), in: CGRect(x: 40, y: y, width: 200, height: 140))
        ctx.draw(SleighArt.reindeer(width: 150, scale: 1, pose: pose, redNose: false), in: CGRect(x: 300, y: y, width: 150, height: 128))
        ctx.draw(SleighArt.reindeer(width: 150, scale: 1, pose: 1 - pose, redNose: true), in: CGRect(x: 520, y: y + 6, width: 150, height: 128))
    }
    try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])?
        .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Development helper: `Lapa --render-ornaments out.png` writes every ornament kind and exits.
if let i = CommandLine.arguments.firstIndex(of: "--render-ornaments"), i + 1 < CommandLine.arguments.count {
    let ctx = CGContext(data: nil, width: 8 * 60, height: 90, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0.03, green: 0.25, blue: 0.2, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: 480, height: 90))
    for k in 0..<OrnamentArt.kinds {
        let s = OrnamentArt.size(radius: 18)
        ctx.draw(OrnamentArt.image(k * 10 + k % 6, radius: 18, scale: 1), in: CGRect(x: CGFloat(k) * 60 + 30 - s.width / 2, y: 4, width: s.width, height: s.height))
    }
    try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])?
        .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Development helper: `Lapa --render-cat out.png` writes the standing cat poses and exits.
if let i = CommandLine.arguments.firstIndex(of: "--render-cat"), i + 1 < CommandLine.arguments.count {
    let ctx = CGContext(data: nil, width: 540, height: 160, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0.85, green: 0.9, blue: 0.96, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: 540, height: 160))
    for pose in 0..<3 {
        ctx.draw(CatArt.standing(width: 160, scale: 1, pose: pose), in: CGRect(x: CGFloat(pose) * 180 + 10, y: 10, width: 160, height: 160 * CatArt.standAspect))
    }
    try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])?
        .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Build helper: `Lapa --render-icon out.png` writes the 1024 px app icon and exits.
if let i = CommandLine.arguments.firstIndex(of: "--render-icon"), i + 1 < CommandLine.arguments.count {
    let n: CGFloat = 1024
    let ctx = CGContext(data: nil, width: Int(n), height: Int(n), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.addPath(tile); ctx.clip()
    let sky = CGGradient(colorsSpace: nil, colors: [CGColor(srgbRed: 0.03, green: 0.11, blue: 0.2, alpha: 1),
                                                     CGColor(srgbRed: 0.09, green: 0.37, blue: 0.65, alpha: 1)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: 924), end: CGPoint(x: 0, y: 100), options: [])
    ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.96, blue: 0.99, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: -150, y: -60, width: 1324, height: 400))
    var rng = SeededRNG(state: 42)
    for _ in 0..<70 {
        let r = CGFloat.random(in: 3...9, using: &rng)
        ctx.setFillColor(CGColor(gray: 1, alpha: CGFloat.random(in: 0.5...1, using: &rng)))
        ctx.fillEllipse(in: CGRect(x: CGFloat.random(in: 100...924, using: &rng), y: CGFloat.random(in: 330...924, using: &rng), width: r, height: r))
    }
    let art = TreeArt(size: CGSize(width: 1000, height: 833), scale: 1)
    art.showsCushion = false
    ctx.draw(art.render(), in: CGRect(x: 512 - 700, y: 120, width: 1000, height: 833))
    try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])?
        .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Development helper: `Lapa --render-tree out.png` writes the tree artwork and exits.
if let i = CommandLine.arguments.firstIndex(of: "--render-tree"), i + 1 < CommandLine.arguments.count {
    let size = CGSize(width: 560 * 1.2, height: 560)
    let art = TreeArt(size: size, scale: 2)
    let tree = art.render()
    let ctx = CGContext(data: nil, width: Int(size.width * 2), height: Int(size.height * 2), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: 2, y: 2)
    ctx.draw(tree, in: CGRect(origin: .zero, size: size))
    let cf = art.catFrame
    ctx.draw(CatArt.body(width: cf.width, scale: 2), in: CGRect(x: cf.minX, y: cf.minY, width: cf.width, height: cf.width * CatArt.aspect))
    let tip = CGSize(width: CatArt.tipSize.width * cf.width, height: CatArt.tipSize.height * cf.width)
    ctx.draw(CatArt.tailTip(width: cf.width, scale: 2),
             in: CGRect(x: cf.minX + CatArt.tailPivot.x * cf.width - tip.width * 0.05,
                        y: cf.minY + CatArt.tailPivot.y * cf.width - tip.height / 2, width: tip.width, height: tip.height))
    let hr = CatArt.headRect
    let awake = CommandLine.arguments.contains("--awake")
    ctx.draw(CatArt.head(width: cf.width, scale: 2, eyesOpen: awake),
             in: CGRect(x: cf.minX + hr.minX * cf.width, y: cf.minY + hr.minY * cf.width, width: hr.width * cf.width, height: hr.height * cf.width))
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
