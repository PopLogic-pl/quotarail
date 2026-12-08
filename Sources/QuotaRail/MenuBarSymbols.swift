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
