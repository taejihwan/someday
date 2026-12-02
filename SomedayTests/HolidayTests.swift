import Foundation
import Testing
@testable import Someday

@Suite("공휴일·대체공휴일")
struct HolidayTests {
    private func substitutes(in year: Int) -> [Date] {
        var result: [Date] = []
        var day = date(year, 1, 1)
        while seoul.component(.year, from: day) == year {
            if KoreanHolidays.holidays(on: day, calendar: seoul).contains(where: \.isSubstitute) {
                result.append(day)
            }
            day = seoul.date(byAdding: .day, value: 1, to: day)!
        }
        return result
    }

    // 정부 발표와 같은지 (관공서의 공휴일에 관한 규정)
    @Test("2025년 대체공휴일: 3/3, 5/6, 10/8")
    func year2025() {
        #expect(substitutes(in: 2025) == [date(2025, 3, 3), date(2025, 5, 6), date(2025, 10, 8)])
    }

    @Test("2026년 대체공휴일: 3/2, 5/25, 8/17, 10/5")
    func year2026() {
        #expect(substitutes(in: 2026) == [date(2026, 3, 2), date(2026, 5, 25), date(2026, 8, 17), date(2026, 10, 5)])
    }

    @Test("2027년: 설날이 일요일에 걸리면 연휴 뒤 첫 평일, 토요일 공휴일도 대체")
    func year2027() {
        #expect(substitutes(in: 2027) == [
            date(2027, 2, 9), date(2027, 8, 16), date(2027, 10, 4), date(2027, 10, 11), date(2027, 12, 27),
        ])
    }

    @Test("2028년: 추석과 개천절이 겹치면 하루 대체")
    func year2028() {
        #expect(substitutes(in: 2028) == [date(2028, 10, 5)])
        #expect(KoreanHolidays.name(on: date(2028, 10, 3), calendar: seoul) == "개천절 · 추석")
    }

    @Test("설날·추석 연휴 3일")
    func lunarHolidays() {
        for day in 16...18 { #expect(KoreanHolidays.name(on: date(2026, 2, day), calendar: seoul) == "설날") }
        for day in 24...26 { #expect(KoreanHolidays.name(on: date(2026, 9, day), calendar: seoul) == "추석") }
        #expect(KoreanHolidays.name(on: date(2026, 5, 24), calendar: seoul) == "부처님오신날")
    }

    @Test("현충일·신정은 주말이어도 대체공휴일 없음, 추석 토요일도 없음")
    func noSubstitute() {
        // 2026-06-06 토요일 현충일
        #expect(!KoreanHolidays.isHoliday(date(2026, 6, 8), calendar: seoul))
        // 2026 추석 9/24(목)~26(토): 토요일은 대체 대상 아님
        #expect(!KoreanHolidays.isHoliday(date(2026, 9, 28), calendar: seoul))
    }

    @Test("선거일")
    func elections() {
        #expect(KoreanHolidays.name(on: date(2026, 6, 3), calendar: seoul) == "지방선거")
    }

    @Test("하루 중 아무 시각이어도 같은 공휴일")
    func anyTimeOfDay() {
        #expect(KoreanHolidays.name(on: date(2026, 12, 25, 23, 59), calendar: seoul) == "성탄절")
    }

    @Test("표에 없는 해도 음력 공휴일을 계산한다")
    func fallbackYears() {
        // 2031년 설날 1/23 (표 밖, 음력 달력으로 계산)
        #expect(KoreanHolidays.name(on: date(2031, 1, 23), calendar: seoul) == "설날")
    }
}
