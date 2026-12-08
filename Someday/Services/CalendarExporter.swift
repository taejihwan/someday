import Foundation
import EventKit
import CoreGraphics

/// Someday 일정을 iPhone 캘린더의 "Someday" 캘린더에 써 넣는다 (한 방향: Someday → iPhone 캘린더)
///
/// 위젯·Siri·Apple Watch·다른 기기에서 Someday 일정을 보려고 쓴다.
/// - 앞뒤 기간(지난 30일 ~ 앞으로 1년)의 회차를 `CalendarExportItem`으로 만들어, 캘린더의 일정과 열쇠(URL)로 짝을 맞춘다
///   (새로 생긴 것은 만들고, 바뀐 것은 고치고, 없어진 것은 지운다)
/// - Someday가 만든 캘린더 안의 일정만 건드린다. 캘린더 id는 UserDefaults에 둔다.
/// - iPhone 캘린더에서 고친 내용은 Someday로 돌아오지 않는다 (다음 동기화 때 Someday 내용으로 덮임)
@MainActor
final class CalendarExporter {
    static let shared = CalendarExporter()

    static let pastDays = 30
    static let futureDays = 365
    private static let calendarIDKey = "exportCalendarID"
    private static let calendarTitle = "Someday"

    private let eventStore = EKEventStore()
    private var pending: Task<Void, Never>?

    var hasAccess: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    func requestAccess() async -> Bool {
        if hasAccess { return true }
        return (try? await eventStore.requestFullAccessToEvents()) ?? false
    }

    /// 바뀔 때마다 불러도 잠깐 모았다가 한 번만 반영한다
    func scheduleSync(_ store: ScheduleStore) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let self else { return }
            _ = self.sync(store)
        }
    }

    /// 지금 바로 맞춘다. 반환: 캘린더에 있는 Someday 일정 수 (권한이 없거나 실패하면 nil)
    @discardableResult
    func sync(_ store: ScheduleStore, now: Date = .now) -> Int? {
        guard hasAccess, let calendar = exportCalendar(create: true) else { return nil }
        let cal = store.calendar
        let today = cal.startOfDay(for: now)
        guard let windowStart = cal.date(byAdding: .day, value: -Self.pastDays, to: today),
              let windowEnd = cal.date(byAdding: .day, value: Self.futureDays + 1, to: today)
        else { return nil }

        let items = store.calendarExportItems(from: windowStart, days: Self.pastDays + Self.futureDays + 1)
        var wanted = Dictionary(items.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })

        // 여러 날 일정이 기간 앞에서 시작했을 수도 있어서 조금 넓게 찾는다
        let searchStart = cal.date(byAdding: .day, value: -60, to: windowStart) ?? windowStart
        let predicate = eventStore.predicateForEvents(withStart: searchStart, end: windowEnd, calendars: [calendar])
        let existing = eventStore.events(matching: predicate)

        do {
            for ekEvent in existing {
                // 기간 앞에서 끝난 옛 일정은 그대로 둔다
                guard ekEvent.startDate >= windowStart else { continue }
                if let key = CalendarExportItem.key(from: ekEvent.url), let item = wanted.removeValue(forKey: key) {
                    if apply(item, to: ekEvent) {
                        try eventStore.save(ekEvent, span: .thisEvent, commit: false)
                    }
                } else {
                    try eventStore.remove(ekEvent, span: .thisEvent, commit: false)
                }
            }
            for item in wanted.values {
                let ekEvent = EKEvent(eventStore: eventStore)
                ekEvent.calendar = calendar
                ekEvent.url = item.url
                _ = apply(item, to: ekEvent)
                try eventStore.save(ekEvent, span: .thisEvent, commit: false)
            }
            try eventStore.commit()
        } catch {
            eventStore.reset()
            return nil
        }
        return items.count
    }

    /// 내보내기를 끌 때: Someday 캘린더를 통째로 지운다
    func removeCalendar() {
        guard hasAccess, let calendar = exportCalendar(create: false) else {
            UserDefaults.standard.removeObject(forKey: Self.calendarIDKey)
            return
        }
        try? eventStore.removeCalendar(calendar, commit: true)
        UserDefaults.standard.removeObject(forKey: Self.calendarIDKey)
    }

    // MARK: - 내부

    /// 바뀐 게 있으면 고치고 true
    private func apply(_ item: CalendarExportItem, to ekEvent: EKEvent) -> Bool {
        let location: String? = item.location.isEmpty ? nil : item.location
        let notes: String? = item.notes.isEmpty ? nil : item.notes
        // 하루 종일 일정은 캘린더가 끝 시각을 그날 23:59:59 등으로 바꿔 저장하므로 날짜만 비교
        func normalized(_ date: Date?) -> Date? {
            guard let date else { return nil }
            return item.isAllDay ? Calendar.current.startOfDay(for: date) : date
        }
        let current: (String?, Bool, Date?, Date?, String?, String?) =
            (ekEvent.title, ekEvent.isAllDay, normalized(ekEvent.startDate), normalized(ekEvent.endDate), ekEvent.location, ekEvent.notes)
        let target: (String?, Bool, Date?, Date?, String?, String?) =
            (item.title, item.isAllDay, normalized(item.start), normalized(item.end), location, notes)
        guard current != target else { return false }
        ekEvent.title = item.title
        ekEvent.isAllDay = item.isAllDay
        ekEvent.startDate = item.start
        ekEvent.endDate = item.end
        ekEvent.location = location
        ekEvent.notes = notes
        return true
    }

    /// Someday 캘린더 (없으면 만든다). 사용자가 캘린더 앱에서 지웠으면 새로 만든다.
    private func exportCalendar(create: Bool) -> EKCalendar? {
        if let id = UserDefaults.standard.string(forKey: Self.calendarIDKey),
           let calendar = eventStore.calendar(withIdentifier: id) {
            return calendar
        }
        guard create, let source = preferredSource() else { return nil }
        let calendar = EKCalendar(for: .event, eventStore: eventStore)
        calendar.title = Self.calendarTitle
        calendar.source = source
        calendar.cgColor = CGColor(red: 0x7C / 255, green: 0x6C / 255, blue: 0xE0 / 255, alpha: 1)   // 라벤더
        do {
            try eventStore.saveCalendar(calendar, commit: true)
            UserDefaults.standard.set(calendar.calendarIdentifier, forKey: Self.calendarIDKey)
            return calendar
        } catch {
            return nil
        }
    }

    /// 새 캘린더를 둘 곳: 기본 캘린더와 같은 곳(보통 iCloud) → 이 iPhone
    private func preferredSource() -> EKSource? {
        if let source = eventStore.defaultCalendarForNewEvents?.source,
           source.sourceType == .calDAV || source.sourceType == .local {
            return source
        }
        return eventStore.sources.first { $0.sourceType == .local }
            ?? eventStore.defaultCalendarForNewEvents?.source
    }
}
