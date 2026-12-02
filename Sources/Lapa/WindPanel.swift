import AppKit

/// The arrow pad: drag the gold handle to set wind direction and strength.
final class WindControl: NSView {
    /// Normalized wind: length 0...1.
    var value = CGVector(dx: 0.12, dy: 0) { didSet { needsDisplay = true } }
    var onChange: ((CGVector) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    private var radius: CGFloat { min(bounds.width, bounds.height) / 2 - 16 }
    private var center: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }

    override func draw(_ dirtyRect: NSRect) {
        let pad = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), xRadius: 16, yRadius: 16)
        NSColor.black.withAlphaComponent(0.28).setFill()
        pad.fill()

        NSColor.white.withAlphaComponent(0.12).setStroke()
        for f in [0.5, 1.0] as [CGFloat] {
            let r = radius * f
            let ring = NSBezierPath(ovalIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            ring.lineWidth = 1
            ring.stroke()
        }
        let cross = NSBezierPath()
        cross.move(to: CGPoint(x: center.x - radius, y: center.y)); cross.line(to: CGPoint(x: center.x + radius, y: center.y))
        cross.move(to: CGPoint(x: center.x, y: center.y - radius)); cross.line(to: CGPoint(x: center.x, y: center.y + radius))
        cross.lineWidth = 1
        cross.stroke()

        let tip = CGPoint(x: center.x + value.dx * radius, y: center.y + value.dy * radius)
        let len = hypot(value.dx, value.dy)
        let accent = NSColor(srgbRed: 0.36, green: 0.62, blue: 0.95, alpha: 1)
        let shaft = NSBezierPath()
        shaft.move(to: center)
        shaft.line(to: tip)
        shaft.lineWidth = 5
        shaft.lineCapStyle = .round
        accent.setStroke()
        shaft.stroke()
        if len > 0.08 {
            let a = atan2(value.dy, value.dx)
            let head = NSBezierPath()
            head.move(to: CGPoint(x: tip.x - cos(a - 0.55) * 13, y: tip.y - sin(a - 0.55) * 13))
            head.line(to: tip)
            head.line(to: CGPoint(x: tip.x - cos(a + 0.55) * 13, y: tip.y - sin(a + 0.55) * 13))
            head.lineWidth = 5
            head.lineCapStyle = .round
            head.lineJoinStyle = .round
            head.stroke()
        }
        NSColor.white.setFill()
        NSBezierPath(ovalIn: CGRect(x: tip.x - 7, y: tip.y - 7, width: 14, height: 14)).fill()
        accent.setFill()
        NSBezierPath(ovalIn: CGRect(x: tip.x - 3.5, y: tip.y - 3.5, width: 7, height: 7)).fill()
    }

    private func set(from event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        var v = CGVector(dx: (p.x - center.x) / radius, dy: (p.y - center.y) / radius)
        let len = hypot(v.dx, v.dy)
        if len > 1 { v = CGVector(dx: v.dx / len, dy: v.dy / len) }
        value = v
        onChange?(v)
    }

    override func mouseDown(with event: NSEvent) { set(from: event) }
    override func mouseDragged(with event: NSEvent) { set(from: event) }
}

/// A frosted, widget-style card (no title bar) that you can drag anywhere, like the one in the Snowy video.
final class WindPanel: NSPanel {
    let control: WindControl
    private let readout = NSTextField(labelWithString: "")

    override var canBecomeKey: Bool { true }

    init(onChange: @escaping (CGVector) -> Void) {
        let size = CGSize(width: 196, height: 236)
        control = WindControl(frame: CGRect(x: 14, y: 40, width: 168, height: 152))
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let glass = NSVisualEffectView(frame: CGRect(origin: .zero, size: size))
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 24
        glass.layer?.masksToBounds = true
        glass.appearance = NSAppearance(named: .darkAqua)

        let title = NSTextField(labelWithString: "❄︎  Rüzgâr")
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .white
        title.frame = CGRect(x: 16, y: size.height - 32, width: 120, height: 18)
        glass.addSubview(title)

        let close = NSButton(title: "✕", target: nil, action: nil)
        close.isBordered = false
        close.font = .systemFont(ofSize: 12, weight: .bold)
        close.contentTintColor = .white.withAlphaComponent(0.7)
        close.frame = CGRect(x: size.width - 34, y: size.height - 34, width: 22, height: 22)
        close.target = self
        close.action = #selector(closePanel)
        glass.addSubview(close)

        control.onChange = { [weak self] v in
            self?.updateReadout(v)
            onChange(v)
        }
        glass.addSubview(control)

        readout.font = .systemFont(ofSize: 11, weight: .medium)
        readout.textColor = .white.withAlphaComponent(0.75)
        readout.frame = CGRect(x: 16, y: 13, width: 100, height: 16)
        glass.addSubview(readout)

        let reset = NSButton(title: "Sıfırla", target: nil, action: nil)
        reset.bezelStyle = .inline
        reset.controlSize = .small
        reset.frame = CGRect(x: size.width - 74, y: 10, width: 60, height: 22)
        reset.target = self
        reset.action = #selector(makeCalm)
        glass.addSubview(reset)

        contentView = glass
        updateReadout(control.value)
    }

    private func updateReadout(_ v: CGVector) {
        let len = hypot(v.dx, v.dy)
        guard len >= 0.05 else { readout.stringValue = "Sakin"; return }
        let names = ["→ doğu", "↗ kuzeydoğu", "↑ yukarı", "↖ kuzeybatı", "← batı", "↙ güneybatı", "↓ aşağı", "↘ güneydoğu"]
        let idx = (Int((atan2(v.dy, v.dx) / (.pi / 4)).rounded()) + 8) % 8
        readout.stringValue = "\(names[idx]) · %\(Int((len * 100).rounded()))"
    }

    func sync(_ v: CGVector) {
        control.value = v
        updateReadout(v)
    }

    @objc private func closePanel() { orderOut(nil) }

    @objc private func makeCalm() {
        control.value = .zero
        control.onChange?(.zero)
    }
}
