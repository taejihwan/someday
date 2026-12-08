import Foundation
import Testing
@testable import Someday

@Suite("반복 종류·종일·설정")
struct RecurrenceTests {
    private func event(_ start: Date, _ recurrence: Recurrence, allDay: Bool = false) -> ScheduleEvent {
        ScheduleEvent(title: "x", start: start, categoryID: "task", repeatRule: .repeating(recurrence), isAllDay: allDay)
    }

    private func days(_ event: ScheduleEvent, from: Date, count: Int) -> [Date] {
        (0..<count).compactMap { seoul.date(byAdding: .day, value: $0, to: from) }
            .filter { event.occurs(on: $0, calendar: seoul) }
    }

    @Test("격일: 이틀마다, 종료일까지")
    func everyOtherDay() {
        let e = event(date(2026, 12, 1, 9), Recurrence(frequency: .daily, interval: 2, until: date(2026, 12, 9)))
        #expect(days(e, from: date(2026, 11, 30), count: 15) == [1, 3, 5, 7, 9].map { date(2026, 12, $0) })
    }

    @Test("매주 월·수, 격주 화")
    func weekly() {
        let monWed = event(date(2026, 11, 30, 9), Recurrence(frequency: .weekly, weekdays: [2, 4], until: date(2026, 12, 13)))
        #expect(days(monWed, from: date(2026, 11, 29), count: 20) == [date(2026, 11, 30), date(2026, 12, 2), date(2026, 12, 7), date(2026, 12, 9)])
        #expect(monWed.repeatText(calendar: seoul)?.hasPrefix("매주 월·수") == true)
        #expect(monWed.occurrenceCount(calendar: seoul) == 4)

        let biweekly = event(date(2026, 12, 1, 9), Recurrence(frequency: .weekly, interval: 2, until: date(2026, 12, 31)))
        #expect(days(biweekly, from: date(2026, 12, 1), count: 31) == [1, 15, 29].map { date(2026, 12, $0) })
        #expect(biweekly.repeatText(calendar: seoul)?.hasPrefix("격주 화") == true)
    }

    @Test("매월 31일은 31일이 없는 달을 건너뛰고, 종료일 없이 계속")
    func monthly() {
        let e = event(date(2026, 1, 31, 9), Recurrence(frequency: .monthly))
        #expect(e.occurs(on: date(2026, 3, 31), calendar: seoul))
        #expect(!e.occurs(on: date(2026, 4, 30), calendar: seoul))
        #expect(e.occurs(on: date(2030, 12, 31), calendar: seoul))
        #expect(e.repeatText(calendar: seoul) == "매월 31일")
    }

    @Test("매년 2월 29일은 윤년에만")
    func yearlyLeapDay() {
        let e = event(date(2028, 2, 29), Recurrence(frequency: .yearly), allDay: true)
        #expect(!e.occurs(on: date(2029, 2, 28), calendar: seoul))
        #expect(e.occurs(on: date(2032, 2, 29), calendar: seoul))
    }

    @Test("매년 음력: 2026년 추석(음력 8월 15일) → 2027·2028년 추석")
    func lunarYearly() {
        let e = event(date(2026, 9, 25), Recurrence(frequency: .yearly, lunar: true), allDay: true)
        #expect(e.occurs(on: date(2027, 9, 15), calendar: seoul))
        #expect(e.occurs(on: date(2028, 10, 3), calendar: seoul))
        #expect(!e.occurs(on: date(2027, 9, 25), calendar: seoul))
        #expect(e.repeatText(calendar: seoul) == "매년 음력 8월 15일")
        let store = emptyStore()
        #expect(store.nextOccurrence(of: e, from: date(2026, 12, 2)) == date(2027, 9, 15))
    }

    @Test("종료일 없는 반복을 '이후 모두' 지우면 그 전날까지로")
    func deleteFollowingWithoutEnd() {
        let store = emptyStore()
        let e = event(date(2026, 1, 15, 9), Recurrence(frequency: .monthly))
        store.add(e)
        store.delete(eventID: e.id, on: date(2026, 6, 15), scope: .thisAndFollowing)
        #expect(store.event(id: e.id)?.repeatRule.recurrence?.until == date(2026, 6, 14))
        #expect(store.event(id: e.id)?.occurs(on: date(2026, 5, 15), calendar: seoul) == true)
        #expect(store.event(id: e.id)?.occurs(on: date(2026, 7, 15), calendar: seoul) == false)
    }

    @Test("저장 칸 왕복, 예전 '종료일까지 매주' 값도 읽기")
    func storedRoundTrip() {
        let rule = RepeatRule.repeating(Recurrence(frequency: .weekly, interval: 2, weekdays: [2, 6], until: date(2027, 1, 1)))
        #expect(RepeatRule(stored: rule.stored) == rule)
        #expect(RepeatRule(stored: StoredRepeat(frequency: nil, until: date(2026, 12, 23))) == .weekly(until: date(2026, 12, 23)))
        #expect(RepeatRule(stored: StoredRepeat()) == .once)
        let lunar = RepeatRule.repeating(Recurrence(frequency: .yearly, lunar: true))
        #expect(RepeatRule(stored: lunar.stored) == lunar)
    }

    @Test("종일·끝 시각 표시, 종일 일정은 목록 맨 위")
    func allDayAndEndTime() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "회의", start: date(2026, 12, 2, 10), categoryID: "task", endTime: date(2026, 12, 2, 11, 30)))
        store.add(ScheduleEvent(title: "휴가", start: date(2026, 12, 2), categoryID: "personal", isAllDay: true))
        let items = store.items(on: date(2026, 12, 2))
        #expect(items.map(\.title) == ["휴가", "회의"])
        #expect(items.first?.trailing == "종일")
        // 시각 글자는 기기 시간대로 찍혀서(테스트 기기는 UTC일 수 있음) "시작–끝" 모양만 확인
        #expect(items.last?.trailing.contains("–") == true)
    }

    @Test("기본 알림 설정: 끄기, 30분 전, 알람 있는 일정은 빼기, 종일은 9시 기준")
    func reminderPreferences() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "수업", start: date(2026, 12, 3, 10), categoryID: "lecture"))
        store.add(ScheduleEvent(title: "알람", start: date(2026, 12, 3, 13), categoryID: "task",
                                alarm: EventAlarm(minutesBefore: 0, soundID: "system")))
        store.add(ScheduleEvent(title: "휴가", start: date(2026, 12, 4), categoryID: "personal", isAllDay: true))
        let now = date(2026, 12, 2)

        #expect(store.reminders(from: now, days: 5).map(\.fireDate) == [date(2026, 12, 3, 9), date(2026, 12, 4, 8)])

        var prefs = store.preferences
        prefs.eventReminderMinutes = 30
        store.apply(prefs)
        #expect(store.reminders(from: now, days: 5).map(\.fireDate) == [date(2026, 12, 3, 9, 30), date(2026, 12, 4, 8, 30)])

        prefs.eventReminderMinutes = nil
        store.apply(prefs)
        #expect(store.reminders(from: now, days: 5).isEmpty)
    }

    @Test("결제 알림 끄기·시각 바꾸기")
    func paymentReminderPreferences() {
        let store = emptyStore()
        store.addPayment(Payment(name: "음악", dayOfMonth: 5, amount: 1))
        var prefs = store.preferences
        prefs.paymentReminderHour = 20
        store.apply(prefs)
        #expect(store.reminders(from: date(2026, 12, 2), days: 5).map(\.fireDate) == [date(2026, 12, 4, 20)])
        prefs.paymentReminderEnabled = false
        store.apply(prefs)
        #expect(store.reminders(from: date(2026, 12, 2), days: 5).isEmpty)
    }

    @Test("월요일 시작: 달력 칸과 이번 주 할 일 범위")
    func mondayStart() {
        let store = emptyStore()
        var prefs = store.preferences
        prefs.weekStartsOnMonday = true
        store.apply(prefs)
        #expect(store.calendar.firstWeekday == 2)
        // 2026년 12월 1일은 화요일 → 월요일 시작이면 앞 빈칸 1개
        #expect(store.calendar.monthGrid(for: date(2026, 12, 1)).prefix(while: { $0 == nil }).count == 1)
        // 12/6(일)은 월요일 시작 주(11/30~12/6)에 들어간다
        store.addTodo(TodoItem(title: "일요일", dueDate: date(2026, 12, 6)))
        #expect(store.weekTodos(today: date(2026, 12, 2)).map(\.title) == ["일요일"])
    }
}

@Suite("한 줄 입력")
struct QuickInputTests {
    private let now = date(2026, 12, 2, 15)   // 수요일 오후 3시

    private func parse(_ text: String) -> QuickInputParser.Result? {
        QuickInputParser.parse(text, now: now, calendar: seoul)
    }

    @Test("내일 오후 3시 팀플")
    func tomorrow() {
        let r = parse("내일 오후 3시 팀플")
        #expect(r?.title == "팀플")
        #expect(r?.start == date(2026, 12, 3, 15))
    }

    @Test("요일·저녁, 다음 주 월요일 10시 반")
    func weekdays() {
        #expect(parse("금요일 저녁 7시 동아리")?.start == date(2026, 12, 4, 19))
        #expect(parse("금요일 저녁 7시 동아리")?.title == "동아리")
        #expect(parse("다음 주 월요일 10시 반 면접")?.start == date(2026, 12, 7, 10, 30))
        #expect(parse("다음 주 월요일 10시 반 면접")?.title == "면접")
    }

    @Test("날짜 쓰는 여러 방법, 종일")
    func dates() {
        let r = parse("12월 25일 종일 여행")
        #expect(r?.start == date(2026, 12, 25))
        #expect(r?.isAllDay == true)
        #expect(r?.title == "여행")
        #expect(parse("12/25 크리스마스 파티")?.start == date(2026, 12, 25, 9))
        #expect(parse("12/25 크리스마스 파티")?.title == "크리스마스 파티")
        #expect(parse("1월 3일 신년회")?.start == date(2027, 1, 3, 9), "지난 날짜면 내년")
    }

    @Test("3시~5시: 오후로 보고 끝 시각까지")
    func timeRange() {
        let r = parse("3시~5시 회의")
        #expect(r?.start == date(2026, 12, 2, 15))
        #expect(r?.endTime == date(2026, 12, 2, 17))
        #expect(r?.title == "회의")
    }

    @Test("매주 월수 9시 전공 수업 → 매주 월·수, 12주 뒤까지")
    func weeklyRepeat() {
        let r = parse("매주 월수 9시 전공 수업")
        #expect(r?.title == "전공 수업")
        #expect(r?.recurrence?.frequency == .weekly)
        #expect(r?.recurrence?.weekdays == [2, 4])
        #expect(r?.start == date(2026, 12, 2, 9))
        #expect(r?.recurrence?.until == date(2027, 2, 24, 9))
    }

    @Test("매주 수업: 제목의 '수'를 요일로 먹지 않음")
    func weeklyKeepsTitle() {
        #expect(parse("매주 수업")?.title == "수업")
    }

    @Test("매월 25일 월세, 매년 음력 8월 15일 추석")
    func monthlyAndLunar() {
        let monthly = parse("매월 25일 월세")
        #expect(monthly?.recurrence?.frequency == .monthly)
        #expect(monthly?.start == date(2026, 12, 25, 9))
        #expect(monthly?.title == "월세")

        let lunar = parse("매년 음력 8월 15일 종일 추석")
        #expect(lunar?.recurrence?.lunar == true)
        #expect(lunar?.start == date(2027, 9, 15), "2027년 추석")
        #expect(lunar?.title == "추석")
    }
}
