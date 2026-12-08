import Foundation

/// iPhone 캘린더의 "Someday" 캘린더에 쓸 일정 한 개 (반복은 회차마다 하나)
struct CalendarExportItem: Equatable {
    /// 회차를 구별하는 열쇠. "event/<id>/2026-12-02", "payment/<id>/2026-12-05"
    /// 캘린더 일정의 URL(someday://occurrence/<key>)에 넣어 두고 다음 동기화 때 짝을 찾는다.
    let key: String
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var location: String = ""
    var notes: String = ""

    static let urlPrefix = "someday://occurrence/"
    var url: URL? { URL(string: Self.urlPrefix + key) }

    static func key(from url: URL?) -> String? {
        guard let text = url?.absoluteString, text.hasPrefix(urlPrefix) else { return nil }
        return String(text.dropFirst(urlPrefix.count))
    }
}

extension ScheduleStore {
    /// 기간 안에서 iPhone 캘린더로 내보낼 일정
    ///
    /// - 반복 일정은 회차마다, 여러 날 일정은 첫날에 한 번(마지막 날까지 이어지게)
    /// - iPhone 캘린더에서 가져온 일정(`externalID`가 "ek:")은 원래 캘린더에 이미 있으므로 뺀다
    /// - 숨긴 카테고리는 빼고, 결제는 설정에 따라 하루 종일 일정으로
    func calendarExportItems(from first: Date, days: Int) -> [CalendarExportItem] {
        let start = calendar.startOfDay(for: first)
        let exported = events.filter { !($0.externalID?.hasPrefix("ek:") ?? false) && isVisible($0.categoryID) }
        var result: [CalendarExportItem] = []

        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let dayText = Self.keyText(day, calendar: calendar)

            for event in exported where event.starts(on: day, calendar: calendar) {
                guard let item = exportItem(event, on: day, dayText: dayText) else { continue }
                result.append(item)
            }

            guard preferences.exportPayments, isVisible(EventCategory.payment.id) else { continue }
            for payment in payments where payment.isDue(on: day, calendar: calendar) {
                result.append(CalendarExportItem(
                    key: "payment/\(payment.id.uuidString)/\(dayText)",
                    title: "\(payment.name) 결제",
                    start: day,
                    end: day,
                    isAllDay: true,
                    notes: [payment.amountText, payment.cycleText, payment.memo].filter { !$0.isEmpty }.joined(separator: " · ")
                ))
            }
        }
        return result
    }

    private func exportItem(_ event: ScheduleEvent, on day: Date, dayText: String) -> CalendarExportItem? {
        let lastDay = event.endDay.map { calendar.startOfDay(for: $0) } ?? day
        let start: Date
        let end: Date
        if event.isAllDay {
            start = day
            end = lastDay
        } else {
            let time = calendar.dateComponents([.hour, .minute], from: event.start)
            guard let occurrence = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: day)
            else { return nil }
            start = occurrence
            if event.endDay != nil {
                // 여러 날: 마지막 날의 끝 시각 (없으면 마지막 날 시작 시각 + 1시간)
                let endParts = calendar.dateComponents([.hour, .minute], from: event.endTime ?? event.start.addingTimeInterval(3600))
                end = calendar.date(bySettingHour: endParts.hour ?? 0, minute: endParts.minute ?? 0, second: 0, of: lastDay)
                    .map { max($0, occurrence) } ?? occurrence
            } else if let endTime = event.endTime, endTime > event.start {
                end = occurrence.addingTimeInterval(endTime.timeIntervalSince(event.start))
            } else {
                end = occurrence.addingTimeInterval(3600)
            }
        }
        return CalendarExportItem(
            key: "event/\(event.id.uuidString)/\(dayText)",
            title: event.title,
            start: start,
            end: end,
            isAllDay: event.isAllDay,
            location: event.location,
            notes: event.memo
        )
    }

    /// 기기 시간대와 상관없이 같은 글자가 나오도록 달력 값으로 만든 날짜 글자
    static func keyText(_ day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
