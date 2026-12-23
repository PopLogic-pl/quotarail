import Foundation

enum QuotaReset {
    static func duration(to reset: Date, from now: Date, locale: Locale) -> String? {
        let seconds = reset.timeIntervalSince(now)
        guard seconds.isFinite, seconds >= 60 else { return nil }
        let hasDays = seconds >= 86_400
        let precision: Double = hasDays ? 3_600 : 60
        var calendar = Calendar.current
        calendar.locale = locale
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.allowedUnits = hasDays ? [.day, .hour] : [.hour, .minute]
        formatter.unitsStyle = .full
        formatter.zeroFormattingBehavior = .dropAll
        return formatter.string(from: (seconds / precision).rounded(.down) * precision)
    }

    static func schedule(for quota: Quota, locale: Locale, calendar: Calendar = .current) -> String? {
        guard let reset = quota.reset else { return nil }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let time = reset.formatted(style.hour().minute(.twoDigits))
        switch quota.cycle ?? (quota.id == "seven_day" ? .weekly : nil) {
        case .weekly:
            let weekday = reset.formatted(style.weekday(.wide)).capitalized(with: locale)
            return weekday + " · " + time
        case .monthly:
            return reset.formatted(style.day().month(.abbreviated).year()) + " · " + time
        case nil:
            return nil
        }
    }
}

extension QuotaReset {
    static func compact(to reset: Date, from now: Date) -> String {
        let minutes = Int(max(0, reset.timeIntervalSince(now)) / 60)
        if minutes < 1 { return tr("In a moment") }
        if minutes < 60 { return tr("in %@", "\(minutes) min") }
        let hours = minutes / 60
        if hours < 24 {
            return tr("in %@", "\(hours) h" + (minutes % 60 == 0 ? "" : " \(minutes % 60) min"))
        }
        let days = hours / 24
        let unit = days == 1 ? tr("day") : tr("days")
        return tr("in %@", "\(days) \(unit)" + (hours % 24 == 0 ? "" : " \(hours % 24) h"))
    }

    static func compactSchedule(for quota: Quota) -> String? {
        guard let reset = quota.reset else { return nil }
        let style = Date.FormatStyle(locale: appLocale)
        let time = reset.formatted(style.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        switch quota.cycle {
        case .weekly: return reset.formatted(style.weekday(.abbreviated)) + " " + time
        case .monthly: return reset.formatted(style.day().month(.abbreviated)) + " " + time
        case nil: return time
        }
    }
}
