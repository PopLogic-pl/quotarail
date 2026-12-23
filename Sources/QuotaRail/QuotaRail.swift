import AppKit
import SwiftUI
import Combine
import Darwin

@main
struct QuotaRail {
    @MainActor
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let args = CommandLine.arguments
        if args.count == 3, args[1] == "--capture-claude", let id = UUID(uuidString: args[2]) {
            if let data = try? captureInput(),
               (try? Storage.captureClaude(id, data: data)) != nil {
                print(tr("QuotaRail · Reading saved"))
            }
            return
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = MenuApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    private static func captureInput() throws -> Data {
        var result = Data()
        while let chunk = try FileHandle.standardInput.read(upToCount: 16_384), !chunk.isEmpty {
            result.append(chunk)
            guard result.count <= 1_048_576 else { throw ReadError.noQuota }
        }
        return result
    }
}

@MainActor
private final class MenuApp: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let store = Store()
    private let popover = NSPopover()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var lastReadout: [String] = []
    private var updates: AnyCancellable?
    private var timer: Timer?
    private var nextRefresh = Date()

    func applicationDidFinishLaunching(_ notification: Notification) {
        status.autosaveName = "quotarail"
        let panel = Panel(store: store) { NSApp.terminate(nil) }
        popover.contentViewController = NSHostingController(rootView: panel)
        popover.contentSize = NSSize(width: PanelLayout.width, height: PanelLayout.height)
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        popover.delegate = self
        popover.animates = false
        if let button = status.button {
            button.target = self
            button.action = #selector(togglePanel)
            button.imagePosition = .noImage
        }
        updates = store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.updateTitle() }
        updateTitle()
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        tick()
        if !UserDefaults.standard.bool(forKey: "openedFirstRun") {
            UserDefaults.standard.set(true, forKey: "openedFirstRun")
            togglePanel()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { togglePanel() }
        return false
    }

    func popoverShouldClose(_ popover: NSPopover) -> Bool {
        NSApp.modalWindow == nil
    }

    @objc private func togglePanel() {
        guard let button = status.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            store.tick()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func tick() {
        store.tick()
        guard !store.accounts.isEmpty, Date() >= nextRefresh else { return }
        nextRefresh = Date().addingTimeInterval(180)
        Task { await store.refresh() }
    }

    private func updateTitle() {
        guard let button = status.button else { return }
        let groups = store.menuBarGroups
        let badges = MenuBarReadout.badges(for: groups.flatMap { $0 })
        let showsPercent = store.showsPercentInMenuBar
        let metrics = groups.map { group in
            group.map { MenuBarReadout.metrics(for: $0, quotas: store.freshQuotas($0)) }
        }
        let descriptions = zip(groups, metrics).flatMap { group, readings in
            zip(group, readings).map { account, values in
                let badge = badges[account.id].map { "\($0) · " } ?? ""
                let detail = values.map { $0.title + " " + $0.value }.joined(separator: ", ")
                return badge + account.provider.name + ", " + account.name + ": " + detail
            }
        }
        let readout = [String(showsPercent), String(store.groupsMenuBarAccounts)] + descriptions
        guard readout != lastReadout else { return }
        lastReadout = readout
        let title = NSMutableAttributedString(string: "")
        let small = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        let figures = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        let bracket: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .bold), .foregroundColor: NSColor.systemRed
        ]
        title.append(NSAttributedString(string: "⟦ ", attributes: bracket))
        if groups.isEmpty {
            title.append(NSAttributedString(string: tr("Agents"), attributes: [.font: small]))
        }
        for (index, group) in groups.enumerated() {
            guard let account = group.first else { continue }
            if index > 0 {
                title.append(NSAttributedString(string: " · ", attributes: [
                    .font: small, .foregroundColor: NSColor.secondaryLabelColor
                ]))
            }
            if let mark = MenuBarSymbols.marks[account.provider] {
                title.append(mark)
                if group.count == 1, let badge = badges[account.id] {
                    title.append(NSAttributedString(string: String(badge), attributes: [
                        .font: NSFont.monospacedDigitSystemFont(ofSize: 8, weight: .semibold),
                        .baselineOffset: 3
                    ]))
                }
            } else {
                title.append(NSAttributedString(string: account.abbreviation, attributes: [.font: small]))
            }
            title.append(NSAttributedString(string: " ", attributes: [.font: small]))
            for (position, values) in metrics[index].enumerated() {
                if position > 0 {
                    title.append(NSAttributedString(string: " │ ", attributes: [
                        .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor
                    ]))
                }
                if values.count == 1 {
                    let number = MenuBarReadout.combinedValue([values[0].value], showsPercent: showsPercent)
                    title.append(NSAttributedString(string: number, attributes: [.font: figures]))
                } else {
                    title.append(MenuBarSymbols.stack(values, showsPercent: showsPercent))
                }
            }
        }
        title.append(NSAttributedString(string: " ⟧", attributes: bracket))
        if !button.attributedTitle.isEqual(to: title) {
            button.attributedTitle = title
        }
        button.toolTip = descriptions.isEmpty ? tr("Agent limits") : descriptions.joined(separator: "\n")
        button.setAccessibilityLabel(descriptions.isEmpty ? tr("Agent limits") : descriptions.joined(separator: ". "))
    }
}
