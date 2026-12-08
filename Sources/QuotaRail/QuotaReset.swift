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
