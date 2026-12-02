import Foundation
import Testing
@testable import Someday

@Suite("반복·여러 날 일정")
struct RepeatTests {
    @Test("매주 반복은 같은 요일에만, 종료일까지만")
    func weeklyOccurrences() {
        let event = weeklyLecture()
        #expect(event.occurs(on: date(2026, 12, 2), calendar: seoul))
        #expect(event.occurs(on: date(2026, 12, 9, 23, 59), calendar: seoul))
        #expect(event.occurs(on: date(2026, 12, 23), calendar: seoul))
        #expect(!event.occurs(on: date(2026, 12, 3), calendar: seoul))
        #expect(!event.occurs(on: date(2026, 11, 25), calendar: seoul), "시작 전 주는 없음")
        #expect(!event.occurs(on: date(2026, 12, 30), calendar: seoul), "종료일 다음 주는 없음")
    }

    @Test("이 일정만 뺀 날은 반복에서 빠지고 횟수도 줄어든다")
    func skippedDay() {
        var event = weeklyLecture()
        #expect(event.repeatText(calendar: seoul)?.contains("4회") == true)
        event.skippedDays = [date(2026, 12, 9)]
        #expect(!event.occurs(on: date(2026, 12, 9), calendar: seoul))
        #expect(event.occurs(on: date(2026, 12, 16), calendar: seoul))
        #expect(event.repeatText(calendar: seoul)?.contains("3회") == true)
    }

    @Test("여러 날 일정은 첫날부터 마지막 날까지, 시작은 첫날만")
    func multiDay() {
        let trip = ScheduleEvent(title: "가족 여행", start: date(2026, 12, 19, 8), categoryID: "personal",
                                 endDay: date(2026, 12, 22))
        #expect(trip.isMultiDay(calendar: seoul))
        for day in 19...22 { #expect(trip.occurs(on: date(2026, 12, day), calendar: seoul)) }
        #expect(!trip.occurs(on: date(2026, 12, 23), calendar: seoul))
        #expect(trip.starts(on: date(2026, 12, 19), calendar: seoul))
        #expect(!trip.starts(on: date(2026, 12, 20), calendar: seoul))
        // 날짜 글자는 기기 시간대로 찍히므로(테스트 기기는 UTC일 수 있음) 일수만 확인
        #expect(trip.spanText(calendar: seoul)?.hasSuffix("(4일)") == true)
    }

    @Test("종료일이 시작일과 같으면 하루 일정")
    func sameDayEndIsNotMultiDay() {
        let event = ScheduleEvent(title: "a", start: date(2026, 12, 2, 9), categoryID: "task", endDay: date(2026, 12, 2))
        #expect(!event.isMultiDay(calendar: seoul))
    }

    @Test("반복 일정 삭제: 이 일정만 / 이후 모두 / 첫 회차에서 이후 모두")
    func deleteScopes() {
        let store = emptyStore()
        let event = weeklyLecture()
        store.add(event)

        store.delete(eventID: event.id, on: date(2026, 12, 9), scope: .thisOnly)
        #expect(store.event(id: event.id)?.skippedDays == [date(2026, 12, 9)])

        store.delete(eventID: event.id, on: date(2026, 12, 16), scope: .thisAndFollowing)
        #expect(store.event(id: event.id)?.repeatRule == .weekly(until: date(2026, 12, 15)))
        #expect(!store.items(on: date(2026, 12, 23)).contains { $0.eventID == event.id })

        store.delete(eventID: event.id, on: date(2026, 12, 2), scope: .thisAndFollowing)
        #expect(store.event(id: event.id) == nil)
    }

    @Test("남은 회차를 모두 빼면 일정이 사라진다")
    func removesWhenAllSkipped() {
        let store = emptyStore()
        let event = ScheduleEvent(title: "두 번", start: date(2026, 12, 2, 10), categoryID: "lecture",
                                  repeatRule: .weekly(until: date(2026, 12, 9)))
        store.add(event)
        store.delete(eventID: event.id, on: date(2026, 12, 2), scope: .thisOnly)
        #expect(store.event(id: event.id) != nil)
        store.delete(eventID: event.id, on: date(2026, 12, 9), scope: .thisOnly)
        #expect(store.event(id: event.id) == nil)
    }

    @Test("반복 일정 수정: 이 일정만 바꾸면 그날만 새 일정")
    func updateThisOnly() {
        let store = emptyStore()
        let event = weeklyLecture()
        store.add(event)

        var edited = event
        edited.title = "보강"
        edited.start = date(2026, 12, 9, 14)
        store.update(edited, on: date(2026, 12, 9), scope: .thisOnly)

        let items = store.items(on: date(2026, 12, 9))
        #expect(items.map(\.title) == ["보강"])
        #expect(store.items(on: date(2026, 12, 16)).map(\.title) == ["전공 수업"])
        #expect(store.events.count == 2)
    }

    @Test("반복 일정 수정: 중간 회차에서 이후 모두 바꾸면 둘로 나뉜다")
    func updateFollowing() {
        let store = emptyStore()
        let event = weeklyLecture()
        store.add(event)

        var edited = event
        edited.title = "전공 수업(강의실 변경)"
        edited.start = date(2026, 12, 16, 10)
        store.update(edited, on: date(2026, 12, 16), scope: .thisAndFollowing)

        #expect(store.items(on: date(2026, 12, 9)).map(\.title) == ["전공 수업"])
        #expect(store.items(on: date(2026, 12, 16)).map(\.title) == ["전공 수업(강의실 변경)"])
        #expect(store.items(on: date(2026, 12, 23)).map(\.title) == ["전공 수업(강의실 변경)"])
    }

    @Test("여러 날 막대: 주가 바뀌면 다음 줄로 이어지고, 겹치면 줄을 나눈다")
    func weekSpans() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "기말", start: date(2026, 12, 15, 9), categoryID: "exam", endDay: date(2026, 12, 19)))
        store.add(ScheduleEvent(title: "여행", start: date(2026, 12, 19, 8), categoryID: "personal", endDay: date(2026, 12, 22)))

        // 12월 13일(일) ~ 19일(토) 주
        let week1 = (13...19).map { Optional(date(2026, 12, $0)) }
        let spans1 = store.weekSpans(week: week1)
        let exam = spans1.first { $0.title == "기말" }
        let trip1 = spans1.first { $0.title == "여행" }
        #expect(exam?.startColumn == 2 && exam?.endColumn == 6 && exam?.lane == 0)
        #expect(trip1?.startColumn == 6 && trip1?.lane == 1, "같은 날(19일) 겹치면 아래 줄")
        #expect(trip1?.continuesAfter == true)

        // 12월 20일(일) ~ 26일(토) 주
        let week2 = (20...26).map { Optional(date(2026, 12, $0)) }
        let trip2 = store.weekSpans(week: week2).first
        #expect(trip2?.startColumn == 0 && trip2?.endColumn == 2 && trip2?.lane == 0)
        #expect(trip2?.continuesBefore == true && trip2?.continuesAfter == false)
    }

    @Test("알림: 일정은 1시간 전, 여러 날 일정은 첫날만")
    func eventReminders() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "여행", start: date(2026, 12, 19, 8), categoryID: "personal", endDay: date(2026, 12, 22)))
        store.add(weeklyLecture())
        let reminders = store.reminders(from: date(2026, 12, 2, 0), days: 30)

        let trip = reminders.filter { $0.title == "여행" }
        #expect(trip.map(\.fireDate) == [date(2026, 12, 19, 7)])
        let lecture = reminders.filter { $0.title == "전공 수업" }
        #expect(lecture.map(\.fireDate) == [2, 9, 16, 23].map { date(2026, 12, $0, 9) })
    }

    @Test("이미 지난 알림은 예약하지 않는다")
    func pastRemindersAreDropped() {
        let store = emptyStore()
        store.add(weeklyLecture())
        let reminders = store.reminders(from: date(2026, 12, 2, 9, 30), days: 30)
        #expect(!reminders.contains { $0.fireDate == date(2026, 12, 2, 9) })
        #expect(reminders.contains { $0.fireDate == date(2026, 12, 9, 9) })
    }

    @Test("검색 결과의 반복 일정 날짜는 오늘 이후 가장 가까운 회차")
    func nextOccurrence() {
        let store = emptyStore()
        let event = weeklyLecture()
        store.add(event)
        #expect(store.nextOccurrence(of: event, from: date(2026, 12, 10)) == date(2026, 12, 16))
        #expect(store.nextOccurrence(of: event, from: date(2027, 1, 5)) == date(2026, 12, 23), "다 지났으면 마지막 회차")
        #expect(store.search("전공", today: date(2026, 12, 10)).first?.date == date(2026, 12, 16))
    }

    @Test("이번 달 일정 수: 여러 날 일정은 한 번만")
    func monthlyCount() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "여행", start: date(2026, 12, 19, 8), categoryID: "personal", endDay: date(2026, 12, 22)))
        store.add(weeklyLecture())
        #expect(store.visibleCount(inMonthOf: date(2026, 12, 1)) == 5)
    }
}
