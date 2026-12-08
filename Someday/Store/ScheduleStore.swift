import SwiftUI
import Observation

@Observable
final class ScheduleStore {
    var events: [ScheduleEvent] = []
    var payments: [Payment] = []
    var todos: [TodoItem] = []
    /// 사용자가 고칠 수 있는 일정 카테고리 (결제 제외)
    var categories: [EventCategory] = EventCategory.defaults
    var hiddenCategoryIDs: Set<String> = []
    /// 사용자 설정. 바꿀 때는 `apply(_:)`로 (주 시작 요일을 달력에 반영)
    private(set) var preferences = Preferences()
    private(set) var calendar: Calendar
    /// 방금 지운 것을 되돌릴 수 있게 지우기 직전 상태 (화면 아래 "되돌리기")
    private(set) var undoSnapshot: UndoSnapshot?

    struct UndoSnapshot: Identifiable {
        let id = UUID()
        let message: String
        let events: [ScheduleEvent]
        let payments: [Payment]
        let todos: [TodoItem]
    }

    /// - withSamples: 예시 일정·결제로 채움 (Xcode 프리뷰, 스크린샷용).
    ///   앱은 false로 만든 뒤 `PersistenceController.load(into:)`로 저장된 데이터를 불러온다.
    init(today: Date = .now, calendar: Calendar = .korean, withSamples: Bool = true) {
        self.calendar = calendar
        if withSamples { loadSamples(today: today) }
    }

    /// 설정을 바꾸고 달력(주 시작 요일)에 반영한다
    func apply(_ newPreferences: Preferences) {
        preferences = newPreferences
        let firstWeekday = newPreferences.weekStartsOnMonday ? 2 : 1
        if calendar.firstWeekday != firstWeekday { calendar.firstWeekday = firstWeekday }
    }

    // MARK: - 변경

    func add(_ event: ScheduleEvent) {
        events.append(event)
    }

    func event(id: UUID) -> ScheduleEvent? {
        events.first { $0.id == id }
    }

    /// 일정 삭제. 반복 일정은 scope에 따라 이 날만 빼거나, 이 날부터 끝을 당긴다.
    func delete(eventID: UUID, on day: Date, scope: EditScope) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        let event = events[index]
        rememberForUndo("'\(event.title)' 일정을 지웠어요")
        let target = calendar.startOfDay(for: day)

        guard event.isRepeating, var recurrence = event.repeatRule.recurrence else {
            events.remove(at: index)
            return
        }
        switch scope {
        case .thisOnly:
            events[index].skippedDays.insert(target)
        case .thisAndFollowing:
            if target <= calendar.startOfDay(for: event.start) {
                events.remove(at: index)
            } else if let dayBefore = calendar.date(byAdding: .day, value: -1, to: target) {
                recurrence.until = min(recurrence.until ?? dayBefore, dayBefore)
                events[index].repeatRule = .repeating(recurrence)
            }
        }
        removeIfEmpty(eventID: eventID)
    }

    /// 일정 수정. `edited`는 원래 일정을 복사해 고친 것 (같은 id).
    /// - 반복 아닌 일정: 그대로 바꿈
    /// - 이 일정만: 원래 반복에서 이 날을 빼고, 고친 내용을 하루 일정으로 추가
    /// - 이후 모두: 원래 반복을 이 날 전에서 끝내고, 고친 내용을 새 일정으로 추가 (첫 회차면 통째로 바꿈)
    func update(_ edited: ScheduleEvent, on day: Date, scope: EditScope) {
        guard let index = events.firstIndex(where: { $0.id == edited.id }) else { return }
        let original = events[index]
        let target = calendar.startOfDay(for: day)

        guard original.isRepeating else {
            events[index] = edited
            return
        }
        switch scope {
        case .thisOnly:
            events[index].skippedDays.insert(target)
            var single = edited.copyWithNewID()
            single.repeatRule = .once
            events.append(single)
        case .thisAndFollowing:
            if target <= calendar.startOfDay(for: original.start) {
                var replaced = edited
                replaced.skippedDays = original.skippedDays
                events[index] = replaced
            } else {
                delete(eventID: original.id, on: day, scope: .thisAndFollowing)
                events.append(edited.copyWithNewID())
            }
        }
        removeIfEmpty(eventID: edited.id)
    }

    /// 반복에서 모든 회차가 빠졌으면 일정 자체를 지운다
    private func removeIfEmpty(eventID: UUID) {
        // 종료일 없는 반복(매월·매년)은 회차가 계속 있으므로 그대로 둔다
        guard let event = event(id: eventID), event.isRepeating, event.repeatRule.recurrence?.until != nil else { return }
        if event.occurrenceCount(calendar: calendar) == 0 {
            events.removeAll { $0.id == eventID }
        }
    }

    // MARK: - 카테고리

    /// 사이드바에 보여 줄 전체 카테고리 (결제 포함)
    var allCategories: [EventCategory] { categories + [.payment] }

    func category(id: String) -> EventCategory {
        if id == EventCategory.payment.id { return .payment }
        // 지운 카테고리를 가리키는 일정은 없지만, 혹시 있으면 회색 "기타"로
        return categories.first { $0.id == id } ?? EventCategory(id: id, name: "기타", colorHex: 0x8E8E93)
    }

    func addCategory(_ category: EventCategory) {
        categories.append(category)
    }

    func updateCategory(_ category: EventCategory) {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else { return }
        categories[index] = category
    }

    /// 카테고리 삭제. 그 카테고리의 일정은 남은 첫 번째 카테고리로 옮긴다. 마지막 하나는 지울 수 없다.
    func deleteCategory(id: String) {
        guard categories.count > 1, let fallback = categories.first(where: { $0.id != id }) else { return }
        categories.removeAll { $0.id == id }
        hiddenCategoryIDs.remove(id)
        for index in events.indices where events[index].categoryID == id {
            events[index].categoryID = fallback.id
        }
    }

    /// 이 카테고리를 쓰는 일정 수 (반복 일정도 1개로)
    func eventCount(categoryID: String) -> Int {
        events.filter { $0.categoryID == categoryID }.count
    }

    func isVisible(_ categoryID: String) -> Bool {
        !hiddenCategoryIDs.contains(categoryID)
    }

    func toggle(_ categoryID: String) {
        if hiddenCategoryIDs.contains(categoryID) {
            hiddenCategoryIDs.remove(categoryID)
        } else {
            hiddenCategoryIDs.insert(categoryID)
        }
    }

    // MARK: - 결제

    func addPayment(_ payment: Payment) {
        payments.append(payment)
    }

    func updatePayment(_ payment: Payment) {
        guard let index = payments.firstIndex(where: { $0.id == payment.id }) else { return }
        payments[index] = payment
    }

    func deletePayment(id: UUID) {
        guard let payment = payments.first(where: { $0.id == id }) else { return }
        rememberForUndo("'\(payment.name)' 결제를 지웠어요")
        payments.removeAll { $0.id == id }
    }

    /// 다음 결제를 "결제 완료"로 표시하거나 취소
    func togglePaid(paymentID: UUID, today: Date = .now) {
        guard let index = payments.firstIndex(where: { $0.id == paymentID }) else { return }
        let due = calendar.startOfDay(for: payments[index].status(today: today, calendar: calendar).next)
        if payments[index].paidDueDates.contains(due) {
            payments[index].paidDueDates.remove(due)
        } else {
            payments[index].paidDueDates.insert(due)
        }
        // 지난 기록은 1년 치만 남긴다
        if let cutoff = calendar.date(byAdding: .year, value: -1, to: today) {
            payments[index].paidDueDates = payments[index].paidDueDates.filter { $0 >= cutoff }
        }
    }

    // MARK: - 할 일

    func addTodo(_ todo: TodoItem) {
        todos.append(todo)
    }

    func updateTodo(_ todo: TodoItem) {
        guard let index = todos.firstIndex(where: { $0.id == todo.id }) else { return }
        todos[index] = todo
    }

    func toggleTodo(id: UUID, now: Date = .now) {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[index].isDone.toggle()
        todos[index].doneAt = todos[index].isDone ? now : nil
    }

    func deleteTodo(id: UUID) {
        guard let todo = todos.first(where: { $0.id == id }) else { return }
        rememberForUndo("'\(todo.title)' 할 일을 지웠어요")
        todos.removeAll { $0.id == id }
    }

    func clearDoneTodos() {
        let count = todos.filter(\.isDone).count
        guard count > 0 else { return }
        rememberForUndo("완료한 할 일 \(count)개를 지웠어요")
        todos.removeAll(where: \.isDone)
    }

    // MARK: - 되돌리기

    private func rememberForUndo(_ message: String) {
        undoSnapshot = UndoSnapshot(message: message, events: events, payments: payments, todos: todos)
    }

    /// 마지막으로 지우기 전 상태로 (지운 뒤 다른 변경이 있었어도 지우기 직전으로 돌아간다)
    func undo() {
        guard let snapshot = undoSnapshot else { return }
        events = snapshot.events
        payments = snapshot.payments
        todos = snapshot.todos
        undoSnapshot = nil
    }

    /// 되돌리기 안내를 닫는다 (id가 주어지면 그 안내일 때만)
    func clearUndo(id: UUID? = nil) {
        guard id == nil || undoSnapshot?.id == id else { return }
        undoSnapshot = nil
    }

    /// 그날 마감인 할 일 (완료 포함)
    func todosDue(on day: Date) -> [TodoItem] {
        todos.filter { $0.dueDate.map { calendar.isDate($0, inSameDayAs: day) } ?? false }
    }

    /// 마감까지 남은 날 (오늘 0, 내일 1, 어제 -1). 마감일이 없으면 nil
    func dDay(of todo: TodoItem, today: Date) -> Int? {
        todo.dueDate.map { calendar.daysBetween(today, $0) }
    }

    /// 사이드바용: 이번 주 토요일까지 마감인 안 한 할 일 (마감 지난 것 포함), 마감 순
    func weekTodos(today: Date) -> [TodoItem] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: today) else { return [] }
        return todos
            .filter { !$0.isDone && ($0.dueDate.map { $0 < week.end } ?? false) }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    /// 마감이 지났는데 안 한 할 일
    func overdueTodos(today: Date) -> [TodoItem] {
        let start = calendar.startOfDay(for: today)
        return todos
            .filter { !$0.isDone && ($0.dueDate.map { $0 < start } ?? false) }
            .sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
    }

    // MARK: - 검색

    struct SearchResult: Identifiable {
        enum Kind { case event, payment, todo }
        let id: String
        let kind: Kind
        let title: String
        let subtitle: String
        let category: EventCategory?
        /// 누르면 달력에서 보여 줄 날짜
        let date: Date?
    }

    /// 일정 제목·카테고리 이름, 결제 이름·메모, 할 일 제목에서 찾는다.
    /// 반복 일정은 오늘 이후 가장 가까운 회차 날짜를 보여 준다.
    func search(_ query: String, today: Date = .now) -> [SearchResult] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        func matches(_ value: String) -> Bool { value.localizedStandardContains(text) }

        var results: [SearchResult] = []
        for event in events {
            let category = self.category(id: event.categoryID)
            guard matches(event.title) || matches(category.name) else { continue }
            let date = nextOccurrence(of: event, from: today) ?? event.start
            var subtitle = DateText.short.string(from: date) + " " + DateText.time.string(from: event.start)
            if let span = event.spanText(calendar: calendar) { subtitle = span }
            if let repeatText = event.repeatText(calendar: calendar) { subtitle += " · " + repeatText }
            results.append(SearchResult(id: "e-\(event.id)", kind: .event, title: event.title,
                                        subtitle: subtitle, category: category, date: date))
        }
        for payment in payments where matches(payment.name) || matches(payment.memo) {
            let next = payment.status(today: today, calendar: calendar).next
            results.append(SearchResult(id: "p-\(payment.id)", kind: .payment, title: payment.name,
                                        subtitle: "\(payment.cycleText) · \(payment.amountText)",
                                        category: payment.displayCategory, date: next))
        }
        for todo in todos where matches(todo.title) {
            let due = todo.dueDate.map { DateText.short.string(from: $0) + " 마감" } ?? "마감일 없음"
            results.append(SearchResult(id: "t-\(todo.id)", kind: .todo, title: todo.title,
                                        subtitle: due + (todo.isDone ? " · 완료" : ""),
                                        category: nil, date: todo.dueDate))
        }
        return results
    }

    /// 오늘 이후(오늘 포함) 가장 가까운 회차. 다 지났으면 마지막 회차.
    func nextOccurrence(of event: ScheduleEvent, from today: Date) -> Date? {
        let start = calendar.startOfDay(for: today)
        let first = calendar.startOfDay(for: event.start)
        guard event.isRepeating, let recurrence = event.repeatRule.recurrence else { return first }
        let last = recurrence.until.map { calendar.startOfDay(for: $0) }

        // 오늘(또는 시작일)부터 앞으로 찾기 — 매년 반복도 찾도록 최대 10년
        var day = max(start, first)
        for _ in 0..<3700 {
            if let last, day > last { break }
            if event.occurs(on: day, calendar: calendar) { return day }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        // 다 지났으면 마지막 회차
        guard var back = last else { return nil }
        while back >= first {
            if event.occurs(on: back, calendar: calendar) { return back }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: back) else { break }
            back = previous
        }
        return nil
    }

    /// 사이드바에 고정한 D-day: 다음 회차(반복) 또는 그날까지 남은 날. 지난 하루 일정은 D+N, 가까운 순
    func pinnedDDays(today: Date) -> [DDayEntry] {
        let start = calendar.startOfDay(for: today)
        return events
            .filter(\.pinnedDDay)
            .compactMap { event -> DDayEntry? in
                guard let day = nextOccurrence(of: event, from: start) else { return nil }
                return DDayEntry(event: event, date: day, days: calendar.daysBetween(start, day))
            }
            .sorted { ($0.days < 0 ? 1 : 0, abs($0.days)) < ($1.days < 0 ? 1 : 0, abs($1.days)) }
    }

    // MARK: - 백업

    /// 백업 파일 내용으로 전부 바꾼다 (가져오기)
    func replaceAll(categories: [EventCategory], events: [ScheduleEvent], payments: [Payment],
                    todos: [TodoItem], hiddenCategoryIDs: Set<String>) {
        self.categories = categories.isEmpty ? EventCategory.defaults : categories
        self.events = events
        self.payments = payments
        self.todos = todos
        self.hiddenCategoryIDs = hiddenCategoryIDs
        undoSnapshot = nil
    }

    // MARK: - 조회

    /// 하루에 보여 줄 일정 + 결제 (숨긴 카테고리 제외)
    func items(on day: Date) -> [DayItem] {
        var result: [DayItem] = []
        let dayKey = Int(calendar.startOfDay(for: day).timeIntervalSince1970)

        for event in events where isVisible(event.categoryID) && event.occurs(on: day, calendar: calendar) {
            let time = calendar.dateComponents([.hour, .minute], from: event.start)
            let isContinuation = !event.starts(on: day, calendar: calendar)
            let dayNumber = calendar.daysBetween(event.start, day) + 1
            result.append(DayItem(
                id: "\(event.id)-\(dayKey)",
                title: event.title,
                // 여러 날 일정은 첫날만 시작 시간, 다음 날부터는 몇째 날인지
                trailing: isContinuation ? "\(dayNumber)일째" : event.timeText,
                category: category(id: event.categoryID),
                repeatText: event.repeatText(calendar: calendar),
                spanText: event.spanText(calendar: calendar),
                isContinuation: isContinuation,
                eventID: event.id,
                hasAlarm: event.alarm != nil && !isContinuation,
                location: event.location.isEmpty ? nil : event.location,
                // 이어지는 여러 날 일정, 종일 일정은 맨 위에
                sortKey: isContinuation ? -3 : event.isAllDay ? -2 : (time.hour ?? 0) * 60 + (time.minute ?? 0)
            ))
        }

        if isVisible(EventCategory.payment.id) {
            for payment in payments where payment.isDue(on: day, calendar: calendar) {
                let paid = payment.isPaid(dueDate: day, calendar: calendar)
                result.append(DayItem(
                    id: "\(payment.id)-\(dayKey)",
                    title: "\(payment.name) 결제",
                    trailing: payment.amountText,
                    category: payment.displayCategory,
                    repeatText: payment.cycleText + (paid ? " · 결제 완료" : ""),
                    sortKey: -1
                ))
            }
        }
        return result.sorted { $0.sortKey < $1.sortKey }
    }

    /// 오늘부터 며칠 동안의 일정을 날짜별로 묶음 (사이드바용)
    func upcoming(from today: Date, days: Int = 30) -> [DayGroup] {
        let start = calendar.startOfDay(for: today)
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            // 여러 날 일정은 시작하는 날에만 보여 준다 (오늘 진행 중인 일정은 오늘에 표시)
            let dayItems = self.items(on: day).filter { offset == 0 || !$0.isContinuation }
            return dayItems.isEmpty ? nil : DayGroup(date: day, items: dayItems)
        }
    }

    /// 달력 한 주(7칸, 이번 달 밖은 nil)에 그릴 여러 날 일정 막대.
    /// 먼저 시작하고 긴 일정부터 비어 있는 가장 위 줄에 놓는다.
    func weekSpans(week: [Date?], maxLanes: Int = 3) -> [WeekSpan] {
        let columns = week.enumerated().compactMap { index, day in day.map { (index, $0) } }
        guard let firstColumn = columns.first, let lastColumn = columns.last else { return [] }

        struct Candidate { let event: ScheduleEvent; let startColumn: Int; let endColumn: Int }
        var candidates: [Candidate] = []
        for event in events where isVisible(event.categoryID) && event.isMultiDay(calendar: calendar) {
            let hits = columns.filter { event.occurs(on: $0.1, calendar: calendar) }
            guard let start = hits.first, let end = hits.last else { continue }
            candidates.append(Candidate(event: event, startColumn: start.0, endColumn: end.0))
        }
        candidates.sort {
            $0.startColumn != $1.startColumn
                ? $0.startColumn < $1.startColumn
                : ($0.endColumn - $0.startColumn) > ($1.endColumn - $1.startColumn)
        }

        var laneEnds: [Int] = []   // 줄마다 마지막으로 차지한 칸
        var result: [WeekSpan] = []
        for candidate in candidates {
            let lane: Int
            if let free = laneEnds.firstIndex(where: { $0 < candidate.startColumn }) {
                lane = free
                laneEnds[free] = candidate.endColumn
            } else {
                guard laneEnds.count < maxLanes else { continue }
                lane = laneEnds.count
                laneEnds.append(candidate.endColumn)
            }
            let event = candidate.event
            result.append(WeekSpan(
                id: "\(event.id)-\(Int(firstColumn.1.timeIntervalSince1970))",
                title: event.title,
                category: category(id: event.categoryID),
                startColumn: candidate.startColumn,
                endColumn: candidate.endColumn,
                lane: lane,
                continuesBefore: candidate.startColumn == firstColumn.0
                    && !calendar.isDate(event.start, inSameDayAs: firstColumn.1),
                continuesAfter: candidate.endColumn == lastColumn.0
                    && !calendar.isDate(event.endDay ?? event.start, inSameDayAs: lastColumn.1)
            ))
        }
        return result
    }

    /// 결제일이 가까운 순서
    func paymentEntries(today: Date) -> [PaymentEntry] {
        payments
            .map { PaymentEntry(payment: $0, status: $0.status(today: today, calendar: calendar)) }
            .sorted { $0.status.daysLeft < $1.status.daysLeft }
    }

    /// 지금부터 며칠 안에 울릴 일정 알람 (울릴 시각 순)
    /// - 알람을 켠 일정만, 시작 시각에서 `minutesBefore`만큼 앞
    /// - 반복 일정은 회차마다, 여러 날 일정은 첫날만 (빠진 날은 제외)
    func alarms(from now: Date, days: Int = 30) -> [ScheduledAlarm] {
        let start = calendar.startOfDay(for: now)
        var result: [ScheduledAlarm] = []
        // 하루 전 알람이 오늘 울리는 내일 일정까지 보려고 하루 더
        for offset in 0...(days + 1) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            for event in events where event.alarm != nil && event.starts(on: day, calendar: calendar) {
                guard let alarm = event.alarm,
                      let occurrence = event.occurrenceStart(on: day, calendar: calendar),
                      let fire = calendar.date(byAdding: .minute, value: -alarm.minutesBefore, to: occurrence),
                      fire > now
                else { continue }
                let when = event.isAllDay ? "\(DateText.short.string(from: day)) 종일" : "\(DateText.short.string(from: occurrence)) \(DateText.time.string(from: occurrence))"
                let body = alarm.minutesBefore == 0 && !event.isAllDay
                    ? "지금 시작해요 · \(DateText.time.string(from: occurrence))"
                    : "\(alarm.offsetText) · \(when)에 시작해요"
                result.append(ScheduledAlarm(
                    id: "alarm-\(event.id)-\(Int(day.timeIntervalSince1970))",
                    title: event.title,
                    body: body,
                    fireDate: fire,
                    soundID: alarm.soundID
                ))
            }
        }
        return result.sorted { $0.fireDate < $1.fireDate }
    }

    /// 지금부터 며칠 안에 울릴 미리 알림 (울릴 시각 순), 설정(`preferences`)을 따른다
    /// - 일정: 알람을 켜지 않은 일정만, 기본 미리 알림 시각(기본 1시간 전). 종일 일정은 오전 9시 기준
    /// - 결제: 결제일 하루 전 설정한 시각(기본 오전 9시), 결제 완료로 표시한 회차는 빼고
    /// 숨긴 카테고리도 알림은 그대로 보낸다 (숨기기는 화면 표시용)
    func reminders(from now: Date, days: Int = 30) -> [Reminder] {
        let start = calendar.startOfDay(for: now)
        var result: [Reminder] = []
        let lead = preferences.eventReminderMinutes

        // 하루 전 알림이 범위 끝에서 울리는 다음 날 일정·결제까지 보려고 하루 더
        for offset in 0...(days + 1) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let dayKey = Int(day.timeIntervalSince1970)

            if let lead {
                // 알람을 켠 일정은 알람이 대신하므로 미리 알림을 또 보내지 않는다
                for event in events where event.alarm == nil && event.starts(on: day, calendar: calendar) {
                    guard let occurrence = event.occurrenceStart(on: day, calendar: calendar),
                          let fire = calendar.date(byAdding: .minute, value: -lead, to: occurrence)
                    else { continue }
                    let body: String
                    if event.isAllDay {
                        body = "\(DateText.short.string(from: day)) 종일 · \(category(id: event.categoryID).name)"
                    } else if lead == 0 {
                        body = "지금 시작해요 · \(category(id: event.categoryID).name)"
                    } else {
                        body = "\(EventAlarm.offsetText(lead).replacingOccurrences(of: " 전", with: " 뒤")) \(DateText.time.string(from: occurrence))에 시작해요 · \(category(id: event.categoryID).name)"
                    }
                    result.append(Reminder(id: "event-\(event.id)-\(dayKey)", title: event.title, body: body, fireDate: fire))
                }
            }

            guard preferences.paymentReminderEnabled else { continue }
            for payment in payments where payment.isDue(on: day, calendar: calendar) && !payment.isPaid(dueDate: day, calendar: calendar) {
                guard let dayBefore = calendar.date(byAdding: .day, value: -Reminder.paymentLeadDays, to: day),
                      let fire = calendar.date(bySettingHour: preferences.paymentReminderHour, minute: 0, second: 0, of: dayBefore)
                else { continue }
                result.append(Reminder(
                    id: "payment-\(payment.id)-\(dayKey)",
                    title: "내일 \(payment.name) 결제일",
                    body: "\(DateText.short.string(from: day))에 \(payment.amountText)이 결제돼요",
                    fireDate: fire
                ))
            }
        }

        return result
            .filter { $0.fireDate > now }
            .sorted { $0.fireDate < $1.fireDate }
    }

    /// 이번 달 일정 수. 여러 날 일정은 이번 달 안에서 한 번만 센다.
    func visibleCount(inMonthOf month: Date) -> Int {
        let days = calendar.daysInMonth(of: month)
        return days.enumerated().reduce(0) { total, entry in
            total + items(on: entry.element).filter { entry.offset == 0 || !$0.isContinuation }.count
        }
    }

    /// 숨김 여부와 상관없이 이번 달 카테고리별 개수
    func count(of category: EventCategory, inMonthOf month: Date) -> Int {
        calendar.daysInMonth(of: month).reduce(0) { total, day in
            if category.isPayment {
                return total + payments.filter { $0.isDue(on: day, calendar: calendar) }.count
            }
            // 여러 날 일정은 시작일(지난달에 시작했으면 이번 달 1일)에만 센다
            let isFirstDay = calendar.isDate(day, inSameDayAs: calendar.startOfMonth(for: month))
            return total + events.filter {
                $0.categoryID == category.id
                    && (isFirstDay ? $0.occurs(on: day, calendar: calendar) : $0.starts(on: day, calendar: calendar))
            }.count
        }
    }

    // MARK: - 예시 데이터

    private func loadSamples(today: Date) {
        let base = calendar.startOfDay(for: today)
        func day(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let date = calendar.date(byAdding: .day, value: offset, to: base)!
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date)!
        }
        func weekday(_ offset: Int) -> Int { calendar.component(.weekday, from: day(offset, 0)) }

        events = [
            ScheduleEvent(title: "전공 수업", start: day(0, 10), categoryID: "lecture",
                          repeatRule: .weekly(until: day(21, 0)),
                          alarm: EventAlarm(minutesBefore: 10, soundID: AlarmSoundLibrary.defaultID),
                          endTime: day(0, 11, 30), location: "공학관 302호"),
            ScheduleEvent(title: "영어 회화", start: day(1, 9), categoryID: "lecture",
                          repeatRule: .repeating(Recurrence(frequency: .weekly, weekdays: [weekday(1), weekday(3)], until: day(28, 0))),
                          endTime: day(1, 10, 15)),
            ScheduleEvent(title: "엄마 생신", start: day(11, 0), categoryID: "personal",
                          repeatRule: .repeating(Recurrence(frequency: .yearly, lunar: true)),
                          isAllDay: true, pinnedDDay: true),
            ScheduleEvent(title: "일정 앱 화면 기획", start: day(0, 14), categoryID: "personal"),
            ScheduleEvent(title: "동아리 MT", start: day(1, 14), categoryID: "meeting", endDay: day(2, 0)),
            ScheduleEvent(title: "친구들과 저녁 약속", start: day(2, 19), categoryID: "meeting"),
            ScheduleEvent(title: "과제 제출 마감", start: day(6, 23, 59), categoryID: "task"),
            ScheduleEvent(title: "전공 퀴즈", start: day(9, 13), categoryID: "exam"),
            ScheduleEvent(title: "기말고사 기간", start: day(13, 9), categoryID: "exam", endDay: day(17, 0), pinnedDDay: true),
            ScheduleEvent(title: "가족 여행", start: day(17, 8), categoryID: "personal", endDay: day(20, 0)),
            ScheduleEvent(title: "팀 프로젝트 발표", start: day(16, 15), categoryID: "task")
        ]

        payments = [
            Payment(name: "휴대폰 요금", dayOfMonth: 25, amount: 55_000, memo: "자동이체"),
            Payment(name: "음악 스트리밍 구독", dayOfMonth: 5, amount: 10_900, memo: "체크카드"),
            Payment(name: "클라우드 저장공간", dayOfMonth: 10, amount: 3_300, colorHex: 0x7C4DDB),
            Payment(name: "교통카드 후불", dayOfMonth: 15, amount: 42_300),
            Payment(name: "도메인 연장", dayOfMonth: 20,  amount: 18_000,
                    cycle: .yearly(month: calendar.component(.month, from: base)))
        ]

        todos = [
            TodoItem(title: "과제 자료 조사", dueDate: calendar.date(byAdding: .day, value: 0, to: base)),
            TodoItem(title: "도서관 책 반납", dueDate: calendar.date(byAdding: .day, value: -1, to: base)),
            TodoItem(title: "발표 슬라이드 만들기", dueDate: calendar.date(byAdding: .day, value: 3, to: base)),
            TodoItem(title: "운동화 사기"),
            TodoItem(title: "장학금 신청서 내기", dueDate: base, isDone: true, doneAt: base),
        ]
    }
}
