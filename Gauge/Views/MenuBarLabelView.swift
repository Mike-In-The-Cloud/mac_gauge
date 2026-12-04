import AppKit
import GaugeCore
import SwiftUI

/// The last label image, reused until the values it shows change.
@MainActor
enum LabelImageCache {
    private static var key = ""
    private static var image: NSImage?

    static func image(for key: String, render: () -> NSImage) -> NSImage {
        if key == self.key, let image { return image }
        let rendered = render()
        self.key = key
        image = rendered
        return rendered
    }
}

struct MenuBarLabelView: View {
    @Bindable var store: MetricsStore
    @Bindable var settings: GaugeSettings

    var body: some View {
        if segments.isEmpty {
            Image(systemName: "gauge.medium")
        } else if settings.menuBarStyle == .icons {
            Image(nsImage: iconsImage)
        } else {
            textLabel.monospacedDigit()
        }
    }

    /// The status item shows only the symbols of a `Text` that mixes images and values, so the
    /// icons style is drawn into one image. It is a template image, tinted by the menu bar,
    /// unless memory pressure needs the RAM value colored.
    private var iconsImage: NSImage {
        let pressure = store.snapshot.memory?.pressure ?? .normal
        let tinted = pressure != .normal
        let key = segments.map { "\($0.symbol)=\(value($0))" }.joined(separator: " ")
            + " \(pressure) \(tinted ? menuBarInk.description : "")"
        return LabelImageCache.image(for: key) {
            renderIcons(pressure: pressure, tinted: tinted)
        }
    }

    /// Drawn with AppKit: `ImageRenderer` set up a renderer of about 90 MB for every new value.
    private func renderIcons(pressure: MemoryPressure, tinted: Bool) -> NSImage {
        let ink = tinted ? menuBarInk : NSColor.black
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        let parts = segments.map { segment in
            let color = segment == .memory && tinted ? NSColor(memoryPressureColor(pressure)) : ink
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
                .applying(NSImage.SymbolConfiguration(paletteColors: [ink]))
            let symbol = NSImage(systemSymbolName: segment.symbol, accessibilityDescription: segment.title)?
                .withSymbolConfiguration(config)
            let text = NSAttributedString(string: value(segment), attributes: [.font: font, .foregroundColor: color])
            return (symbol: symbol, text: text)
        }

        let symbolGap: CGFloat = 3
        let segmentGap: CGFloat = 8
        let height = ceil(max(font.ascender - font.descender, parts.map { $0.symbol?.size.height ?? 0 }.max() ?? 0))
        let width = ceil(parts.enumerated().reduce(CGFloat(0)) { total, item in
            let symbolWidth = item.element.symbol.map { $0.size.width + symbolGap } ?? 0
            return total + (item.offset == 0 ? 0 : segmentGap) + symbolWidth + item.element.text.size().width
        })

        let image = NSImage(size: NSSize(width: max(width, 1), height: max(height, 1)), flipped: false) { _ in
            var x: CGFloat = 0
            for (offset, part) in parts.enumerated() {
                if offset > 0 { x += segmentGap }
                if let symbol = part.symbol {
                    symbol.draw(in: NSRect(
                        x: x, y: (height - symbol.size.height) / 2,
                        width: symbol.size.width, height: symbol.size.height
                    ))
                    x += symbol.size.width + symbolGap
                }
                let size = part.text.size()
                part.text.draw(at: NSPoint(x: x, y: (height - size.height) / 2))
                x += size.width
            }
            return true
        }
        image.isTemplate = !tinted
        return image
    }

    /// Label color for the menu bar's current light or dark appearance.
    /// A template image is tinted by the menu bar itself, so only tinted images depend on it.
    private var menuBarInk: NSColor {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? .white : .black
    }

    /// One `Text`, because a MenuBarExtra label may show only the first view of a stack.
    private var textLabel: Text {
        let separator = " \u{00B7} "
        return segments.map(segmentText).enumerated().reduce(Text(verbatim: "")) { label, item in
            item.offset == 0 ? item.element : Text("\(label)\(separator)\(item.element)")
        }
    }

    private func segmentText(_ segment: MenuBarSegment) -> Text {
        let color = segment == .memory ? memoryPressureColor(store.snapshot.memory?.pressure) : Color.primary
        let valueText = Text(verbatim: value(segment)).foregroundStyle(color)
        return Text("\(LabelFormatter.menuBarName(segment)) \(valueText)")
    }

    private var segments: [MenuBarSegment] {
        LabelFormatter.visibleSegments(settings.menuBarSegments, fans: store.snapshot.fans)
    }

    private func value(_ segment: MenuBarSegment) -> String {
        LabelFormatter.menuBarValue(segment, store.snapshot, unit: settings.temperatureUnit)
    }
}
