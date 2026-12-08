import Foundation
import EventKit

/// iPhone 기본 캘린더(EventKit)에서 일정을 가져온다
///
/// - 기간 안의 일정을 회차마다 하나씩 "그날만" 일정으로 가져온다 (기본 캘린더의 반복 규칙은 옮기지 않음)
/// - 하루 종일 일정이 여러 날이면 여러 날 일정(endDay)으로
/// - `externalID`(캘린더 일정 id + 시작 시각)로 이미 가져온 일정은 건너뛴다
@MainActor
final class CalendarImporter {
    let eventStore = EKEventStore()

    enum Access {
        case granted, denied, notDetermined
    }

    var access: Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess, .authorized: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    func requestAccess() async -> Bool {
        (try? await eventStore.requestFullAccessToEvents()) ?? false
    }

    /// 일정을 볼 수 있는 캘린더 목록
    func calendars() -> [EKCalendar] {
        eventStore.calendars(for: .event).sorted { $0.title < $1.title }
    }

    /// 기간 안 일정을 앱 일정으로 바꾼다. 이미 가져온 것(existingIDs)은 뺀다.
    func events(from start: Date, to end: Date, calendarIDs: Set<String>,
                categoryID: String, existingIDs: Set<String>, calendar: Calendar) -> [ScheduleEvent] {
        let selected = calendars().filter { calendarIDs.contains($0.calendarIdentifier) }
        guard !selected.isEmpty else { return [] }
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: selected)

        return eventStore.events(matching: predicate).compactMap { item in
            let externalID = Self.externalID(for: item)
            guard !existingIDs.contains(externalID) else { return nil }
            return Self.convert(item, categoryID: categoryID, externalID: externalID, calendar: calendar)
        }
    }

    nonisolated static func externalID(for item: EKEvent) -> String {
        let base = item.calendarItemExternalIdentifier ?? item.eventIdentifier ?? UUID().uuidString
        return "ek:\(base)@\(Int(item.startDate.timeIntervalSince1970))"
    }

    /// EKEvent → ScheduleEvent (테스트하기 쉽게 값만 받는 버전은 `convert(title:...)`)
    nonisolated static func convert(_ item: EKEvent, categoryID: String, externalID: String, calendar: Calendar) -> ScheduleEvent {
        var event = convert(title: item.title ?? "", start: item.startDate, end: item.endDate, isAllDay: item.isAllDay,
                            categoryID: categoryID, externalID: externalID, calendar: calendar)
        event.location = item.location ?? ""
        event.memo = item.notes ?? ""
        return event
    }

    nonisolated static func convert(title: String, start: Date, end: Date, isAllDay: Bool,
                        categoryID: String, externalID: String, calendar: Calendar) -> ScheduleEvent {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        let startTime = isAllDay ? calendar.startOfDay(for: start) : start
        // 끝나는 순간이 자정이면 그 전날까지로 본다 (하루 종일 일정, 자정에 끝나는 일정)
        let lastMoment = max(start, end.addingTimeInterval(-1))
        let lastDay = calendar.startOfDay(for: lastMoment)
        let isMultiDay = lastDay > calendar.startOfDay(for: start)
        // 하루 안에 끝나는 시간 일정은 끝 시각도 가져온다 (여러 날이면 마지막 날의 끝 시각)
        let hasEndTime = !isAllDay && end > start
        return ScheduleEvent(
            title: trimmed.isEmpty ? "(제목 없음)" : trimmed,
            start: startTime,
            categoryID: categoryID,
            endDay: isMultiDay ? lastDay : nil,
            externalID: externalID,
            isAllDay: isAllDay,
            endTime: hasEndTime ? end : nil
        )
    }
}
