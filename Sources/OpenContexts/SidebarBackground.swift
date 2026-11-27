import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum SidebarBackgroundStyle: String, CaseIterable, Identifiable {
    case coastal, plain, custom
    var id: String { rawValue }
    var titleKey: String {
        switch self {
        case .coastal: "Coastal Breeze"
        case .plain: "No background image"
        case .custom: "Custom image"
        }
    }
}

@MainActor
final class SidebarBackgroundView: NSView {
    private var image: NSImage?
    private var imageURL: URL?

    func updateImage(at url: URL?) {
        guard url != imageURL else { return }
        imageURL = url
        image = url.flatMap(NSImage.init(contentsOf:))
        isHidden = image == nil
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let image, image.size.width > 0, image.size.height > 0 else { return }
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        // Match the source MSIME skin's surface and 24% cover image treatment.
        let surface = dark ? NSColor(srgbRed: 18 / 255, green: 41 / 255, blue: 35 / 255, alpha: 1)
                           : NSColor(srgbRed: 247 / 255, green: 250 / 255, blue: 246 / 255, alpha: 1)
        surface.setFill()
        bounds.fill()
        NSBezierPath(rect: bounds).addClip()
        let scale = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        image.draw(in: NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                             width: size.width, height: size.height),
                   from: .zero, operation: .sourceOver, fraction: 0.24, respectFlipped: true, hints: nil)
    }

    var hasImage: Bool { image != nil }
}

struct SidebarBackgroundSettings: View {
    @ObservedObject var preferences: SidebarPersonalPreferences
    var language: AppLanguage
    @State private var importError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker(L10n.text("Background image", language: language), selection: Binding(
                    get: { preferences.backgroundStyle }, set: { preferences.backgroundStyle = $0 }
                )) {
                    ForEach(SidebarBackgroundStyle.allCases.filter {
                        $0 != .custom || preferences.customBackgroundURL != nil
                    }) { style in
                        Text(L10n.text(style.titleKey, language: language)).tag(style)
                    }
                }
                .labelsHidden()
                Button(L10n.text("Choose image…", language: language), action: chooseImage)
            }
            if let importError { Text(importError).font(.caption).foregroundStyle(.red) }
        }
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try preferences.importBackground(from: url)
            importError = nil
        } catch {
            importError = L10n.text("Could not load background image", language: language)
        }
    }
}
