import Foundation
import Testing
@testable import Someday

@Suite("일정 알람")
struct AlarmTests {
    private func lectureWithAlarm(_ minutes: Int, sound: String = "builtin:alarm-marimba") -> ScheduleEvent {
        var event = weeklyLecture()   // 12/2~12/23 매주 수요일 10시
        event.alarm = EventAlarm(minutesBefore: minutes, soundID: sound)
        return event
    }

    @Test("반복 일정은 회차마다 시작 N분 전, 고른 소리 그대로")
    func weekly() {
        let store = emptyStore()
        store.add(lectureWithAlarm(10))
        let alarms = store.alarms(from: date(2026, 12, 1), days: 30)
        #expect(alarms.map(\.fireDate) == [2, 9, 16, 23].map { date(2026, 12, $0, 9, 50) })
        #expect(alarms.allSatisfy { $0.soundID == "builtin:alarm-marimba" && $0.title == "전공 수업" })
        #expect(Set(alarms.map(\.id)).count == 4, "회차마다 다른 id")
    }

    @Test("이 일정만 뺀 날은 울리지 않음")
    func skippedDay() {
        let store = emptyStore()
        var event = lectureWithAlarm(0)
        event.skippedDays = [date(2026, 12, 9)]
        store.add(event)
        #expect(store.alarms(from: date(2026, 12, 1), days: 30).map(\.fireDate)
                == [2, 16, 23].map { date(2026, 12, $0, 10) })
    }

    @Test("여러 날 일정은 첫날에만")
    func multiDay() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "여행", start: date(2026, 12, 19, 8), categoryID: "personal",
                                endDay: date(2026, 12, 22), alarm: EventAlarm(minutesBefore: 30, soundID: "system")))
        #expect(store.alarms(from: date(2026, 12, 1), days: 30).map(\.fireDate) == [date(2026, 12, 19, 7, 30)])
        #expect(store.items(on: date(2026, 12, 19)).first?.hasAlarm == true)
        #expect(store.items(on: date(2026, 12, 20)).first?.hasAlarm == false)
    }

    @Test("하루 전 알람은 전날 같은 시각, 범위 끝 다음 날 일정도 포함")
    func dayBefore() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "시험", start: date(2026, 12, 11, 13), categoryID: "exam",
                                alarm: EventAlarm(minutesBefore: 1440, soundID: "system")))
        #expect(store.alarms(from: date(2026, 12, 2), days: 8).map(\.fireDate) == [date(2026, 12, 10, 13)])
    }

    @Test("이미 지난 알람, 알람 없는 일정은 빼기")
    func pastAndNone() {
        let store = emptyStore()
        store.add(lectureWithAlarm(10))
        store.add(ScheduleEvent(title: "알람 없음", start: date(2026, 12, 3, 9), categoryID: "task"))
        let alarms = store.alarms(from: date(2026, 12, 2, 9, 55), days: 10)
        #expect(alarms.map(\.fireDate) == [date(2026, 12, 9, 9, 50)])
    }

    @Test("반복 일정을 이 일정만 고쳐도 알람은 따라간다")
    func updateKeepsAlarm() {
        let store = emptyStore()
        let event = lectureWithAlarm(5)
        store.add(event)
        var edited = event
        edited.start = date(2026, 12, 9, 14)
        store.update(edited, on: date(2026, 12, 9), scope: .thisOnly)
        let fires = store.alarms(from: date(2026, 12, 1), days: 30).map(\.fireDate)
        #expect(fires.contains(date(2026, 12, 9, 13, 55)))
        #expect(!fires.contains(date(2026, 12, 9, 9, 55)))
    }

    @Test("알람 시각 글자")
    func offsetText() {
        #expect(EventAlarm.offsetText(0) == "정시")
        #expect(EventAlarm.offsetText(10) == "10분 전")
        #expect(EventAlarm.offsetText(60) == "1시간 전")
        #expect(EventAlarm.offsetText(1440) == "하루 전")
    }

    @Test("기본 소리 파일이 앱 안에 있다")
    func builtinSoundsBundled() {
        for sound in AlarmSoundLibrary.builtin {
            #expect(AlarmSoundLibrary.url(for: sound) != nil, "\(sound.name) 파일 없음")
        }
        #expect(AlarmSoundLibrary.sound(id: "custom:없는-소리").id == AlarmSoundLibrary.defaultID, "지운 내 소리는 기본 소리로")
    }
}
