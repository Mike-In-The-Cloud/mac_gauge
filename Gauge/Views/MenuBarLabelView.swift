import AppKit
import GaugeCore
import SwiftUI

struct MenuBarLabelView: View {
    @Bindable var store: MetricsStore
    @Bindable var settings: GaugeSettings

    var body: some View {
        if settings.menuBarSegments.isEmpty {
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
        let ink = tinted ? Color(nsColor: menuBarInk) : Color.black
        let content = HStack(spacing: 8) {
            ForEach(settings.menuBarSegments, id: \.self) { segment in
                HStack(spacing: 3) {
                    Image(systemName: segment.symbol)
                    Text(verbatim: value(segment))
                        .foregroundStyle(segment == .memory && tinted ? memoryPressureColor(pressure) : ink)
                }
            }
        }
        .font(.system(size: 13).monospacedDigit())
        .foregroundStyle(ink)

        let renderer = ImageRenderer(content: content)
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = !tinted
        return image
    }

    /// Label color for the menu bar's current light or dark appearance.
    private var menuBarInk: NSColor {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? .white : .black
    }

    /// One `Text`, because a MenuBarExtra label may show only the first view of a stack.
    private var textLabel: Text {
        let separator = " \u{00B7} "
        return settings.menuBarSegments.map(segmentText).enumerated().reduce(Text(verbatim: "")) { label, item in
            item.offset == 0 ? item.element : Text("\(label)\(separator)\(item.element)")
        }
    }

    private func segmentText(_ segment: MenuBarSegment) -> Text {
        let color = segment == .memory ? memoryPressureColor(store.snapshot.memory?.pressure) : Color.primary
        let valueText = Text(verbatim: value(segment)).foregroundStyle(color)
        return Text("\(LabelFormatter.menuBarName(segment)) \(valueText)")
    }

    private func value(_ segment: MenuBarSegment) -> String {
        LabelFormatter.menuBarValue(segment, store.snapshot, unit: settings.temperatureUnit)
    }
}
