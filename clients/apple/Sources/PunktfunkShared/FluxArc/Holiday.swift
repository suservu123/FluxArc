#if os(macOS)
import Foundation

// MARK: - Holiday
// Which holiday is today, lunar dates included.
public enum Holiday: String, CaseIterable, Sendable {
    case newYear = "New Year", tetEve = "Before Tết", tet = "Tết", valentine = "Valentine", womensDay = "Women's Day", whiteDay = "White Day"
    case stPatrick = "St. Patrick's Day", easter = "Easter", songkran = "Songkran", hungKings = "Hùng Kings", nationalDay = "Vietnam Day"
    case mothersDay = "Mother's Day", childrensDay = "Children's Day", midAutumn = "Mid-Autumn", diwali = "Diwali", halloween = "Halloween"
    case muertos = "Día de Muertos", thanksgiving = "Thanksgiving", christmas = "Christmas"

    private static func solar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    public static func lunar(_ date: Date, zone: TimeZone = .current) -> (month: Int, day: Int) {
        var calendar = Calendar(identifier: .chinese)
        if #available(macOS 26, *) { calendar = Calendar(identifier: .vietnamese) }
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.month, .day, .isLeapMonth], from: date)
        return (parts.isLeapMonth == true ? 0 : parts.month ?? 0, parts.day ?? 0)
    }

    public static func lastDayBeforeTet(from date: Date, zone: TimeZone = .current) -> Int {
        let solar = solar(zone)
        var last = 30
        for offset in 0..<400 {
            let moon = lunar(solar.date(byAdding: .day, value: offset, to: date) ?? date, zone: zone)
            if offset > 0, moon == (1, 1) { return last }
            last = moon.day
        }
        return 30
    }

    public static func on(_ date: Date, zone: TimeZone = .current) -> Holiday? {
        let solar = solar(zone)
        func shifted(_ offset: Int) -> Date { solar.date(byAdding: .day, value: offset, to: date) ?? date }

        switch lunar(date, zone: zone) {
        case (12, 26...): return .tetEve
        case (1, 1...6): return .tet
        case (3, 9...10): return .hungKings
        case (8, 12...15): return .midAutumn
        default: break
        }

        let parts = solar.dateComponents([.year, .month, .day, .weekday], from: date)
        let year = parts.year ?? 0, month = parts.month ?? 0, day = parts.day ?? 0
        func isWeekday(_ weekday: Int, number: Int, in wanted: Int) -> Bool {
            [0, 1].contains { offset in
                let that = solar.dateComponents([.month, .weekday, .weekdayOrdinal], from: shifted(offset))
                return that.month == wanted && that.weekday == weekday && that.weekdayOrdinal == number
            }
        }
        if isWeekday(1, number: 2, in: 5) { return .mothersDay }
        if isWeekday(5, number: 4, in: 11) { return .thanksgiving }
        if (0...2).contains(where: { solar.dateComponents([.month, .day], from: shifted($0)) == easter(year) }) { return .easter }
        if (month, day) != (10, 31), [0, 1].contains(where: { offset in
            let that = solar.dateComponents([.month, .day], from: shifted(offset))
            let key = (that.month ?? 0) * 100 + (that.day ?? 0)
            return (1017...1115).contains(key) && lunar(shifted(offset), zone: zone).day == 1
        }) { return .diwali }

        switch (month, day) {
        case (12, 30...31), (1, 1...2): return .newYear
        case (2, 13...14): return .valentine
        case (3, 7...8): return .womensDay
        case (3, 13...14): return .whiteDay
        case (3, 16...17): return .stPatrick
        case (4, 13...15): return .songkran
        case (4, 29...30), (5, 1), (9, 1...2): return .nationalDay
        case (5, 31), (6, 1): return .childrensDay
        case (10, 25...31): return .halloween
        case (11, 1...2): return .muertos
        case (12, 15...26): return .christmas
        default: return nil
        }
    }

    private static func easter(_ year: Int) -> DateComponents {
        let a = year % 19, b = year / 100, c = year % 100
        let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
        let sum = h + l - 7 * ((a + 11 * h + 22 * l) / 451) + 114
        return DateComponents(month: sum / 31, day: sum % 31 + 1)
    }
}
// End: Holiday
#endif
