import Foundation

enum MenuBarReadout {
    enum Group: Int {
        case claudePersonal, codex, cursor, antigravity, claudeAdditional, copilot
    }

    static func group(of account: Account) -> Group {
        switch account.provider {
        case .codex: return .codex
        case .cursor: return .cursor
        case .antigravity: return .antigravity
        case .copilot: return .copilot
        case .claude:
            let profile = URL(fileURLWithPath: account.path.expanded).standardizedFileURL.path
            if account.path.isEmpty || profile == NSHomeDirectory() + "/.claude" { return .claudePersonal }
            return .claudeAdditional
        }
    }

    static func ordered(_ accounts: [Account]) -> [Account] {
        accounts.enumerated().sorted { lhs, rhs in
            let left = group(of: lhs.element)
            let right = group(of: rhs.element)
            return left == right ? lhs.offset < rhs.offset : left.rawValue < right.rawValue
        }.map(\.element)
    }

    static func accountGroups(_ accounts: [Account], combined: Bool) -> [[Account]] {
        guard combined else { return accounts.map { [$0] } }
        let byProvider = Dictionary(grouping: accounts, by: \.provider)
        var seen = Set<Provider>()
        return accounts.compactMap { account in
            guard seen.insert(account.provider).inserted, let siblings = byProvider[account.provider] else { return nil }
            return siblings.enumerated().sorted { lhs, rhs in
                let left = lhs.element.menuBarPosition ?? 1
                let right = rhs.element.menuBarPosition ?? 1
                return left == right ? lhs.offset < rhs.offset : left < right
            }.map(\.element)
        }
    }

    static func combinedValue(_ values: [String], showsPercent: Bool) -> String {
        let numbers = values.map { $0.hasSuffix("%") ? String($0.dropLast()) : $0 }
        let suffix = showsPercent && values.contains(where: { $0.hasSuffix("%") }) ? "%" : ""
        return numbers.joined(separator: "/") + suffix
    }

    static func badges(for accounts: [Account]) -> [UUID: Int] {
        let grouped = Dictionary(grouping: accounts, by: \.provider)
        var badges: [UUID: Int] = [:]
        for group in grouped.values where group.count > 1 {
            for (index, account) in group.enumerated() {
                badges[account.id] = index + 1
            }
        }
        return badges
    }

    static func value(for account: Account, quotas: [Quota]) -> String {
        func quota(_ id: String) -> Quota? { quotas.first { $0.id == id } }
        if let ids = account.menuBarQuotaIDs {
            return combinedValue(ids.isEmpty ? ["–"] : ids.map { quota($0)?.value ?? "–" },
                                 showsPercent: true)
        }
        let weekly = quota("seven_day")
        let session = quota("five_hour")

        switch group(of: account) {
        case .claudePersonal:
            let main = weekly ?? session
            if let fable = quota("fable-weekly") { return pair(main, fable) }
            return main?.value ?? "–"
        case .claudeAdditional:
            return pair(session, weekly)
        case .codex:
            return (quota("codex-primary") ?? quota("codex-secondary") ?? quotas.first)?.value ?? "–"
        case .cursor:
            if quota("auto") != nil || quota("api") != nil { return pair(quota("auto"), quota("api")) }
            return quota("total")?.value ?? "–"
        case .antigravity:
            return pair(quota("gemini-5h"), quota("gemini-weekly"))
        case .copilot:
            return (quota("premium_interactions") ?? quota("premium_requests") ?? quotas.first)?.value ?? "–"
        }
    }

    static func defaultQuotaIDs(for account: Account, quotas: [Quota]) -> [String] {
        let available = Set(quotas.map(\.id))
        let weekly = available.contains("seven_day") ? "seven_day" : nil
        let session = available.contains("five_hour") ? "five_hour" : nil
        switch group(of: account) {
        case .claudePersonal:
            return [weekly ?? session ?? "seven_day", "fable-weekly"]
        case .claudeAdditional: return ["five_hour", "seven_day"]
        case .codex:
            return [["codex-primary", "codex-secondary"].first(where: available.contains)
                    ?? quotas.first?.id ?? "codex-primary"]
        case .cursor:
            return available.contains("total") && !available.contains("auto") && !available.contains("api")
                ? ["total"] : ["auto", "api"]
        case .antigravity: return ["gemini-5h", "gemini-weekly"]
        case .copilot:
            return [["premium_interactions", "premium_requests"].first(where: available.contains)
                    ?? quotas.first?.id ?? "premium_interactions"]
        }
    }

    private static func pair(_ first: Quota?, _ second: Quota?) -> String {
        guard first != nil || second != nil else { return "–" }
        let left = first.map { String($0.value.dropLast()) } ?? "–"
        let right = second.map { String($0.value.dropLast()) } ?? "–"
        return left + "/" + right + "%"
    }
}
