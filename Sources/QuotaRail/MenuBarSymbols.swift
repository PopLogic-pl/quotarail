import AppKit

@MainActor
enum MenuBarSymbols {
    static let marks = Dictionary(uniqueKeysWithValues: Provider.allCases.compactMap { provider -> (Provider, NSAttributedString)? in
        let configuration = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            .applying(.init(hierarchicalColor: .labelColor))
        guard let image = NSImage(systemSymbolName: provider.symbol, accessibilityDescription: provider.name)?
            .withSymbolConfiguration(configuration) else { return nil }
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: -2, width: image.size.width, height: image.size.height)
        return (provider, NSAttributedString(attachment: attachment))
    })
}
