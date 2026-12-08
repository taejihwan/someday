import Foundation
import Testing
@testable import Someday

@Suite("iPhone 캘린더로 보내기")
struct CalendarExportTests {
    @Test("반복은 회차마다, 건너뛴 날·가져온 일정은 빼고, 끝 시각은 길이 그대로")
    func repeatingOccurrences() {
        let store = emptyStore()
        var lecture = weeklyLecture()
        lecture.endTime = date(2026, 12, 2, 11, 30)
        lecture.skippedDays = [date(2026, 12, 9)]
        store.add(lecture)
        store.add(ScheduleEvent(title: "가져온 일정", start: date(2026, 12, 3, 9), categoryID: "task", externalID: "ek:abc@1"))

        let items = store.calendarExportItems(from: date(2026, 12, 1), days: 31)
        #expect(items.map(\.start) == [date(2026, 12, 2, 10), date(2026, 12, 16, 10), date(2026, 12, 23, 10)])
        #expect(items.map(\.end) == [date(2026, 12, 2, 11, 30), date(2026, 12, 16, 11, 30), date(2026, 12, 23, 11, 30)])
        #expect(items.first?.key == "event/\(lecture.id.uuidString)/2026-12-02")
        #expect(items.first.flatMap { CalendarExportItem.key(from: $0.url) } == items.first?.key)
    }

    @Test("여러 날 일정은 첫날 한 번, 종일은 마지막 날까지, 끝 시각 없으면 1시간")
    func multiDayAndAllDay() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "여행", start: date(2026, 12, 10), categoryID: "personal",
                                endDay: date(2026, 12, 12), isAllDay: true, location: "제주"))
        store.add(ScheduleEvent(title: "회의", start: date(2026, 12, 4, 15), categoryID: "task", memo: "회의실 B"))

        let items = store.calendarExportItems(from: date(2026, 12, 1), days: 31)
        #expect(items.map(\.title) == ["회의", "여행"])
        #expect(items[0].end == date(2026, 12, 4, 16))
        #expect(items[0].notes == "회의실 B")
        #expect(items[1].isAllDay)
        #expect(items[1].start == date(2026, 12, 10))
        #expect(items[1].end == date(2026, 12, 12))
        #expect(items[1].location == "제주")
    }

    @Test("결제일은 설정에 따라 종일 일정으로")
    func payments() {
        let store = emptyStore()
        store.addPayment(Payment(name: "음악", dayOfMonth: 5, amount: 10_900))
        #expect(store.calendarExportItems(from: date(2026, 12, 1), days: 31).map(\.title) == ["음악 결제"])

        var prefs = store.preferences
        prefs.exportPayments = false
        store.apply(prefs)
        #expect(store.calendarExportItems(from: date(2026, 12, 1), days: 31).isEmpty)
    }
}
