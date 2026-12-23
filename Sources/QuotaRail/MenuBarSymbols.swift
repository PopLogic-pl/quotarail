import AppKit

enum ProviderArtwork {
    static func image(for provider: Provider) -> NSImage? {
        guard let url = Bundle.main.url(forResource: provider.rawValue, withExtension: "png",
                                        subdirectory: "ProviderIcons") else { return nil }
        return NSImage(contentsOf: url)
    }
}

@MainActor
enum MenuBarSymbols {
    static let marks = Dictionary(uniqueKeysWithValues: Provider.allCases.compactMap { provider -> (Provider, NSAttributedString)? in
        let configuration = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            .applying(.init(hierarchicalColor: .labelColor))
        guard let image = ProviderArtwork.image(for: provider) ?? NSImage(systemSymbolName: provider.symbol, accessibilityDescription: provider.name)?
            .withSymbolConfiguration(configuration) else { return nil }
        let attachment = NSTextAttachment()
        attachment.image = image
        let scale = min(16 / image.size.width, 13 / image.size.height)
        let height = image.size.height * scale
        attachment.bounds = CGRect(x: 0, y: (9 - height) / 2,
                                   width: image.size.width * scale, height: height)
        return (provider, NSAttributedString(attachment: attachment))
    })
}

extension MenuBarSymbols {
    static func stack(_ metrics: [MenuBarReadout.Metric], showsPercent: Bool) -> NSAttributedString {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
        let labels = metrics.map { metric in
            NSAttributedString(
                string: MenuBarReadout.combinedValue([metric.value], showsPercent: showsPercent),
                attributes: [.font: font, .foregroundColor: NSColor.labelColor]
            )
        }
        let pairs = stride(from: 0, to: labels.count, by: 2).map { labels[$0...].prefix(2) }
        let widths = pairs.map { pair in ceil(pair.map { $0.size().width }.max() ?? 0) }
        let gap: CGFloat = 4
        let width = widths.reduce(0, +) + gap * CGFloat(pairs.count - 1)
        let size = NSSize(width: width, height: 22)
        let attachment = NSTextAttachment()
        attachment.image = NSImage(size: size, flipped: false) { _ in
            var origin: CGFloat = 0
            for (pair, width) in zip(pairs, widths) {
                for (index, label) in pair.enumerated() {
                    let x = origin + floor((width - label.size().width) / 2)
                    label.draw(at: NSPoint(x: x, y: index == 0 ? 10 : 0))
                }
                origin += width + gap
            }
            return true
        }
        attachment.bounds = NSRect(origin: NSPoint(x: 0, y: -7), size: size)
        return NSAttributedString(attachment: attachment)
    }
}
