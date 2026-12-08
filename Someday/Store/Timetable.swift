import Foundation

/// 시간표 한 칸 (시각이 있는 하루 일정의 한 회차)
struct TimetableBlock: Identifiable {
    let id: String
    let eventID: UUID
    let title: String
    let location: String
    let category: EventCategory
    let day: Date
    /// 주 안에서 몇째 날(0~6)
    let column: Int
    /// 자정부터 몇 분
    let startMinute: Int
    let endMinute: Int
    /// 겹치는 일정끼리 나란히 놓을 자리
    var lane = 0
    var laneCount = 1
}

extension ScheduleStore {
    /// day가 들어 있는 주의 7일 (설정의 주 시작 요일 기준)
    func week(containing day: Date) -> [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? calendar.startOfDay(for: day)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// 한 주의 시간표. 하루 종일·여러 날 일정은 빼고(`allDayEvents(on:)`), 겹치면 나란히.
    func timetableBlocks(week: [Date]) -> [TimetableBlock] {
        var result: [TimetableBlock] = []
        for (column, day) in week.enumerated() {
            var blocks: [TimetableBlock] = []
            for event in events where isVisible(event.categoryID) && !event.isAllDay
                && !event.isMultiDay(calendar: calendar) && event.occurs(on: day, calendar: calendar) {
                let time = calendar.dateComponents([.hour, .minute], from: event.start)
                let start = (time.hour ?? 0) * 60 + (time.minute ?? 0)
                var length = 60
                if let endTime = event.endTime, endTime > event.start {
                    length = max(15, Int(endTime.timeIntervalSince(event.start) / 60))
                }
                blocks.append(TimetableBlock(
                    id: "\(event.id)-\(column)",
                    eventID: event.id,
                    title: event.title,
                    location: event.location,
                    category: category(id: event.categoryID),
                    day: day,
                    column: column,
                    startMinute: start,
                    endMinute: min(24 * 60, start + length)
                ))
            }
            result += Self.arrangeLanes(blocks.sorted { ($0.startMinute, $0.endMinute) < ($1.startMinute, $1.endMinute) })
        }
        return result
    }

    /// 그날의 하루 종일·여러 날 일정 (시간표 위 줄)
    func allDayEvents(on day: Date) -> [ScheduleEvent] {
        events.filter {
            isVisible($0.categoryID) && ($0.isAllDay || $0.isMultiDay(calendar: calendar)) && $0.occurs(on: day, calendar: calendar)
        }
    }

    /// 시작 순으로 놓인 하루 블록에 자리를 정한다. 서로 이어서 겹치는 묶음마다 자리 수를 같게.
    private static func arrangeLanes(_ sorted: [TimetableBlock]) -> [TimetableBlock] {
        var result: [TimetableBlock] = []
        var cluster: [TimetableBlock] = []
        var laneEnds: [Int] = []
        var clusterEnd = 0

        func flush() {
            let count = max(1, laneEnds.count)
            result += cluster.map { var block = $0; block.laneCount = count; return block }
            cluster = []
            laneEnds = []
        }

        for var block in sorted {
            if !cluster.isEmpty && block.startMinute >= clusterEnd { flush() }
            if let free = laneEnds.firstIndex(where: { $0 <= block.startMinute }) {
                block.lane = free
                laneEnds[free] = block.endMinute
            } else {
                block.lane = laneEnds.count
                laneEnds.append(block.endMinute)
            }
            clusterEnd = cluster.isEmpty ? block.endMinute : max(clusterEnd, block.endMinute)
            cluster.append(block)
        }
        flush()
        return result
    }
}
