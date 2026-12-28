import AppKit
import Combine
import OpenContextsCore
import SpriteKit

@MainActor
final class KittyStickerPanel: NSPanel {
    init(handle: KittyDragHandle) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 48, height: 48),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = handle
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

@MainActor
final class KittyDragHandle: NSView {
    var onClick: ((Int) -> Void)?
    var onDragBegan: (() -> Void)?
    var onDragChanged: ((CGPoint) -> Void)?
    var onDragEnded: (() -> Void)?
    private let spriteView = SKView()
    private let scene = SKScene(size: CGSize(width: 48, height: 48))
    private let sticker = SKSpriteNode()
    private var motionEnabled = false
    private var dragOrigin: CGPoint?
    private var dragging = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        if let url = L10n.resources?.url(forResource: "KittyHandle", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            sticker.texture = SKTexture(image: image)
        }
        sticker.size = scene.size
        sticker.position = CGPoint(x: 24, y: 24)
        sticker.warpGeometry = Self.earWarp(amount: 0)
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill
        scene.addChild(sticker)
        spriteView.allowsTransparency = true
        spriteView.preferredFramesPerSecond = 30
        spriteView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(spriteView)
        NSLayoutConstraint.activate([
            spriteView.leadingAnchor.constraint(equalTo: leadingAnchor),
            spriteView.trailingAnchor.constraint(equalTo: trailingAnchor),
            spriteView.topAnchor.constraint(equalTo: topAnchor),
            spriteView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        spriteView.presentScene(scene)
        spriteView.isPaused = true
        setAccessibilityRole(.image)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateMotion),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    private static func earWarp(amount: Float) -> SKWarpGeometryGrid {
        let divisions = 24
        let source = (0...divisions).flatMap { row in
            (0...divisions).map { column in
                SIMD2<Float>(Float(column) / Float(divisions), Float(row) / Float(divisions))
            }
        }
        return SKWarpGeometryGrid(columns: divisions, rows: divisions, sourcePositions: source,
                                 destinationPositions: source.map { KittyEarMotion.destination($0, amount: amount) })
    }

    func setMotionEnabled(_ enabled: Bool) {
        guard motionEnabled != enabled else { return }
        motionEnabled = enabled
        updateMotion()
    }

    @objc private func updateMotion() {
        sticker.removeAction(forKey: "ear-breeze")
        sticker.warpGeometry = Self.earWarp(amount: 0)
        let shouldAnimate = motionEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        spriteView.isPaused = !shouldAnimate
        guard shouldAnimate else { return }
        let times = (0...120).map { Double($0) * KittyEarMotion.cycleDuration / 120 }
        let warps = times.map { Self.earWarp(amount: KittyEarMotion.amount(at: $0)) }
        guard let breeze = SKAction.animate(withWarps: warps, times: times.map { NSNumber(value: $0) }) else { return }
        // The sampled curve already eases naturally and meets smoothly at the loop boundary.
        breeze.timingMode = .linear
        sticker.run(.repeatForever(breeze), withKey: "ear-breeze")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) {
        dragOrigin = event.window?.convertPoint(toScreen: event.locationInWindow)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragOrigin, let pointer = event.window?.convertPoint(toScreen: event.locationInWindow) else { return }
        let delta = CGPoint(x: pointer.x - dragOrigin.x, y: pointer.y - dragOrigin.y)
        if !dragging {
            guard hypot(delta.x, delta.y) >= 3 else { return }
            dragging = true
            NSCursor.closedHand.push()
            onDragBegan?()
        }
        onDragChanged?(delta)
    }

    override func mouseUp(with event: NSEvent) {
        guard dragOrigin != nil else { return }
        dragOrigin = nil
        if dragging {
            dragging = false
            NSCursor.pop()
            onDragEnded?()
        } else {
            onClick?(event.clickCount)
        }
    }

    var hasSticker: Bool { sticker.texture != nil }

    func smokeEarAnimationRendersLocally() -> Bool {
        guard let stillData = snapshot()?.tiffRepresentation,
              let movedData = snapshot(earAmount: -1)?.tiffRepresentation,
              let still = NSBitmapImageRep(data: stillData),
              let moved = NSBitmapImageRep(data: movedData),
              still.pixelsWide == moved.pixelsWide, still.pixelsHigh == moved.pixelsHigh else { return false }
        var changedPixels = 0
        for y in 0..<still.pixelsHigh {
            for x in 0..<still.pixelsWide where still.colorAt(x: x, y: y) != moved.colorAt(x: x, y: y) {
                changedPixels += 1
                // Image rows run from the top: only the upper-left ear may change.
                guard Float(x) < Float(still.pixelsWide) * 0.42,
                      Float(y) < Float(still.pixelsHigh) * 0.46 else { return false }
            }
        }
        return changedPixels > 0
    }

    /// Render only this app's sprite for UI-test snapshots, without capturing the desktop.
    func snapshot(earAmount: Float = 0) -> NSImage? {
        let original = sticker.warpGeometry
        sticker.warpGeometry = Self.earWarp(amount: earAmount)
        defer { sticker.warpGeometry = original }
        guard let image = spriteView.texture(from: scene, crop: CGRect(origin: .zero, size: scene.size))?.cgImage() else { return nil }
        return NSImage(cgImage: image, size: scene.size)
    }
}

/// Values are scoped to a display, and positions are stored relative to its visible area.
@MainActor
final class SidebarPersonalPreferences: @preconcurrency ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    private let defaults: UserDefaults
    private let key: String

    init(screen: NSScreen, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        let uuid = CGDisplayCreateUUIDFromDisplayID(id).map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String } ?? String(id)
        key = "kittySidebar.\(uuid)"
    }

    var offsetFromTopLeft: CGPoint? {
        get {
            guard let values = defaults.dictionary(forKey: key + ".position"),
                  let x = values["x"] as? Double, let y = values["y"] as? Double,
                  x.isFinite, y.isFinite else { return nil }
            return CGPoint(x: x, y: y)
        }
        set {
            guard newValue != offsetFromTopLeft else { return }
            objectWillChange.send()
            if let newValue {
                defaults.set(["x": Double(newValue.x), "y": Double(newValue.y)], forKey: key + ".position")
            } else {
                defaults.removeObject(forKey: key + ".position")
            }
        }
    }

    static func selfCheck(screen: NSScreen, defaults: UserDefaults) -> Bool {
        let preferences = Self(screen: screen, defaults: defaults)
        let offset = CGPoint(x: 123, y: 45)
        preferences.offsetFromTopLeft = offset
        preferences.opacity = 0.6
        let reloaded = Self(screen: screen, defaults: defaults)
        guard reloaded.offsetFromTopLeft == offset, reloaded.opacity == 0.6 else { return false }
        preferences.opacity = -5
        guard reloaded.opacity == 0.25 else { return false }
        preferences.opacity = .infinity
        guard reloaded.opacity == 0.25 else { return false }
        preferences.opacity = 2
        preferences.offsetFromTopLeft = nil
        guard reloaded.opacity == 1, reloaded.offsetFromTopLeft == nil,
              preferences.backgroundStyle == .coastal,
              let source = preferences.backgroundImageURL else { return false }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("OpenContexts-background-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        do {
            try preferences.importBackground(from: source, storageDirectory: directory)
            guard reloaded.backgroundStyle == .custom, let imported = reloaded.backgroundImageURL,
                  try Data(contentsOf: source) == Data(contentsOf: imported) else { return false }
        } catch { return false }
        preferences.backgroundStyle = .plain
        guard reloaded.backgroundImageURL == nil else { return false }
        preferences.backgroundStyle = .coastal
        return reloaded.backgroundImageURL == source
    }

    var backgroundStyle: SidebarBackgroundStyle {
        get { SidebarBackgroundStyle(rawValue: defaults.string(forKey: key + ".backgroundStyle") ?? "") ?? .coastal }
        set {
            guard newValue != backgroundStyle else { return }
            objectWillChange.send()
            defaults.set(newValue.rawValue, forKey: key + ".backgroundStyle")
        }
    }

    var customBackgroundURL: URL? {
        defaults.string(forKey: key + ".backgroundPath").map { URL(fileURLWithPath: $0) }
    }

    var backgroundImageURL: URL? {
        switch backgroundStyle {
        case .coastal: L10n.resources?.url(forResource: "CoastalBreeze", withExtension: "jpg")
        case .plain: nil
        case .custom: customBackgroundURL
        }
    }

    func importBackground(from source: URL, storageDirectory: URL? = nil) throws {
        guard let image = NSImage(contentsOf: source), image.isValid else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let directory = storageDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("OpenContexts/Backgrounds", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
        try FileManager.default.copyItem(at: source, to: destination)
        objectWillChange.send()
        defaults.set(destination.path, forKey: key + ".backgroundPath")
        defaults.set(SidebarBackgroundStyle.custom.rawValue, forKey: key + ".backgroundStyle")
    }

    var opacity: Double {
        get {
            let saved = defaults.object(forKey: key + ".opacity") as? Double ?? 1
            return saved.isFinite ? min(max(saved, 0.25), 1) : 1
        }
        set {
            guard newValue.isFinite else { return }
            let clamped = min(max(newValue, 0.25), 1)
            guard clamped != opacity else { return }
            objectWillChange.send()
            defaults.set(clamped, forKey: key + ".opacity")
        }
    }
}

@MainActor
final class SidebarRailView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// The two shaded pleats ride the lower edge as the panel folds up.
@MainActor
final class SidebarFoldView: NSView {
    static let height: CGFloat = 40
    var onExpand: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        onExpand?()
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let shadow = NSColor.black.withAlphaComponent(dark ? 0.48 : 0.22)
        let light = NSColor.white.withAlphaComponent(dark ? 0.21 : 0.72)
        let crease = NSGradient(starting: shadow, ending: .clear)
        let lip = NSGradient(starting: .clear, ending: light)
        for y: CGFloat in [0, 6] {
            lip?.draw(in: NSRect(x: 0, y: y, width: bounds.width, height: 4), angle: 90)
            crease?.draw(in: NSRect(x: 0, y: y + 4, width: bounds.width, height: 2), angle: 90)
        }
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: bounds.midX - 6, y: 28))
        arrow.line(to: NSPoint(x: bounds.midX, y: 23))
        arrow.line(to: NSPoint(x: bounds.midX + 6, y: 28))
        arrow.lineWidth = 2.5
        arrow.lineCapStyle = .round
        arrow.lineJoinStyle = .round
        NSColor.labelColor.withAlphaComponent(0.65).setStroke()
        arrow.stroke()
    }
}
