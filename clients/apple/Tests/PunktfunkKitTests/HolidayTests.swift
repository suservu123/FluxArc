#if os(macOS)
import XCTest
import PunktfunkShared

final class HolidayTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!

    private func holiday(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Holiday? {
        var solar = Calendar(identifier: .gregorian)
        solar.timeZone = zone
        return Holiday.on(solar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!, zone: zone)
    }

    func testFixedHolidaysStartAndEndOnTheirDays() {
        XCTAssertNil(holiday(2026, 12, 29))
        XCTAssertEqual(holiday(2026, 12, 30, hour: 0), .newYear)
        XCTAssertEqual(holiday(2027, 1, 2, hour: 23), .newYear)
        XCTAssertNil(holiday(2027, 1, 3, hour: 0))
        XCTAssertEqual(holiday(2027, 2, 14), .valentine)
        XCTAssertEqual(holiday(2027, 3, 14), .whiteDay)
        XCTAssertNil(holiday(2027, 3, 15))
        XCTAssertEqual(holiday(2027, 4, 30), .nationalDay)
        XCTAssertEqual(holiday(2027, 9, 2), .nationalDay)
        XCTAssertEqual(holiday(2027, 10, 31), .halloween)
        XCTAssertEqual(holiday(2027, 12, 25), .christmas)
    }

    func testTetRunsFromTheTwentySixthToTheSixth() {
        XCTAssertNil(holiday(2027, 2, 1))
        XCTAssertEqual(holiday(2027, 2, 2), .tetEve)
        XCTAssertEqual(holiday(2027, 2, 5, hour: 23), .tetEve)
        XCTAssertEqual(holiday(2027, 2, 6, hour: 0), .tet)
        XCTAssertEqual(holiday(2027, 2, 11), .tet)
        XCTAssertNil(holiday(2027, 2, 12))
        XCTAssertEqual(holiday(2028, 1, 25), .tetEve)
    }

    func testTheYearsLastLunarDayIsTwentyNineOrThirty() {
        func last(_ year: Int, _ month: Int, _ day: Int) -> Int {
            var solar = Calendar(identifier: .gregorian)
            solar.timeZone = zone
            return Holiday.lastDayBeforeTet(from: solar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!, zone: zone)
        }
        XCTAssertEqual(last(2026, 12, 27), 29)
        XCTAssertEqual(last(2027, 2, 5), 29)
        XCTAssertEqual(last(2032, 12, 1), 30)
    }

    func testMovingHolidays() {
        XCTAssertEqual(holiday(2026, 9, 25), .midAutumn)
        XCTAssertEqual(holiday(2027, 9, 15), .midAutumn)
        XCTAssertEqual(holiday(2027, 4, 16), .hungKings)
        XCTAssertEqual(holiday(2027, 3, 28), .easter)
        XCTAssertNil(holiday(2027, 3, 29))
        XCTAssertEqual(holiday(2028, 4, 16), .easter)
        XCTAssertEqual(holiday(2027, 5, 9), .mothersDay)
        XCTAssertNil(holiday(2027, 5, 10))
        XCTAssertEqual(holiday(2027, 11, 25), .thanksgiving)
        XCTAssertNil(holiday(2027, 11, 26))
        for (year, month, day) in [(2026, 11, 8), (2027, 10, 29), (2028, 10, 17), (2029, 11, 5)] { XCTAssertEqual(holiday(year, month, day), .diwali) }
        XCTAssertEqual(holiday(2027, 10, 30), .halloween)
    }

    func testWorldHolidaysOnFixedDays() {
        for (month, day, name) in [(3, 8, Holiday.womensDay), (3, 17, .stPatrick), (4, 13, .songkran), (6, 1, .childrensDay), (11, 2, .muertos)] {
            XCTAssertEqual(holiday(2027, month, day), name)
        }
    }

    func testTetWinsOverValentine() {
        XCTAssertEqual(holiday(2029, 2, 14), .tet)
    }
}
#endif
