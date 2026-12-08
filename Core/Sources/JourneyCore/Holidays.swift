import Foundation

/// Swedish public holidays ("röda dagar") plus Midsummer Eve, Christmas Eve and New Year's Eve (days off in practice).
public enum SwedishHolidays {
    /// The name of the holiday on that calendar day, or nil. Uses `calendar` for year/month/day.
    public static func name(_ date: Date, calendar: Calendar = .current) -> String? {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        switch (m, d) {
        case (1, 1): return "New Year's Day"
        case (1, 6): return "Epiphany"
        case (5, 1): return "May Day"
        case (6, 6): return "National Day"
        case (12, 24): return "Christmas Eve"
        case (12, 25): return "Christmas Day"
        case (12, 26): return "Boxing Day"
        case (12, 31): return "New Year's Eve"
        default: break
        }
        let weekday = calendar.component(.weekday, from: date) // 1 = Sunday
        if m == 6, (19...25).contains(d), weekday == 6 { return "Midsummer Eve" }
        if m == 6, (20...26).contains(d), weekday == 7 { return "Midsummer Day" }
        if weekday == 7, (m == 10 && d == 31) || (m == 11 && d <= 6) { return "All Saints' Day" }

        let (em, ed) = easter(y)
        guard let easterDate = calendar.date(from: DateComponents(year: y, month: em, day: ed)),
              let start = calendar.dateComponents([.day], from: easterDate, to: calendar.startOfDay(for: date)).day
        else { return nil }
        switch start {
        case -2: return "Good Friday"
        case 0: return "Easter Sunday"
        case 1: return "Easter Monday"
        case 39: return "Ascension Day"
        case 49: return "Whit Sunday"
        default: return nil
        }
    }

    public static func isHoliday(_ date: Date, calendar: Calendar = .current) -> Bool {
        name(date, calendar: calendar) != nil
    }

    /// "2026-12-25" style day text (same format as `Day.text` in Decoding.swift) → name or nil.
    public static func name(day: String, calendar: Calendar = .current) -> String? {
        guard let d = Day.date(day, calendar: calendar) else { return nil }
        return name(d, calendar: calendar)
    }

    /// Easter Sunday by the anonymous Gregorian algorithm.
    static func easter(_ y: Int) -> (month: Int, day: Int) {
        let a = y % 19, b = y / 100, c = y % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return (month, day)
    }
}
