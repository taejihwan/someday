import SwiftUI

/// 오늘 · 이번 주 한눈에 보기
/// - 오늘: 공휴일, 일정, 결제, 오늘 마감 할 일 + 마감 지난 할 일
/// - 이번 주: 일요일~토요일 날짜별로 묶어서
struct AgendaView: View {
    @Environment(ScheduleStore.self) private var store

    enum Mode: Hashable { case today, week }

    var onSelectDay: (Date) -> Void = { _ in }
    var onEdit: (UUID, Date) -> Void = { _, _ in }

    @State private var mode: Mode = .today
    private let today = Date.now

    private var calendar: Calendar { store.calendar }

    var body: some View {
        List {
            Section {
                Picker("보기", selection: $mode) {
                    Text("오늘").tag(Mode.today)
                    Text("이번 주").tag(Mode.week)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            switch mode {
            case .today:
                let overdue = store.overdueTodos(today: today)
                if !overdue.isEmpty {
                    Section("마감 지난 할 일") {
                        ForEach(overdue) { todo in todoRow(todo, showsDate: true) }
                    }
                }
                daySection(today, title: DateText.dayTitle.string(from: today) + " · 오늘")
            case .week:
                ForEach(store.daysOfWeek(containing: today), id: \.self) { day in
                    let isToday = calendar.isDate(day, inSameDayAs: today)
                    daySection(day, title: DateText.short.string(from: day) + (isToday ? " · 오늘" : ""))
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(mode == .today ? "오늘" : "이번 주")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func daySection(_ day: Date, title: String) -> some View {
        let holiday = KoreanHolidays.name(on: day, calendar: calendar)
        let items = store.items(on: day)
        let todos = store.todosDue(on: day)

        Section {
            if let holiday {
                Label(holiday, systemImage: "flag.fill")
                    .foregroundStyle(Color.holidayText)
            }
            ForEach(items) { item in
                Button {
                    if let eventID = item.eventID { onEdit(eventID, day) } else { onSelectDay(day) }
                } label: {
                    HStack(spacing: 10) {
                        Circle().fill(item.category.color).frame(width: 9, height: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                            if let detail = item.spanText ?? item.repeatText {
                                Text(detail).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(item.trailing).font(.footnote).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            ForEach(todos) { todo in todoRow(todo, showsDate: false) }
            if holiday == nil && items.isEmpty && todos.isEmpty {
                Text("일정이 없어요").foregroundStyle(.secondary)
            }
        } header: {
            Button {
                onSelectDay(day)
            } label: {
                HStack {
                    Text(title)
                    Spacer()
                    Text("달력에서 보기").font(.caption)
                }
            }
            .accessibilityHint("달력에서 이 날짜를 열어요")
        }
    }

    private func todoRow(_ todo: TodoItem, showsDate: Bool) -> some View {
        TodoRow(todo: todo, showsDate: showsDate, calendar: calendar) {
            withAnimation { store.toggleTodo(id: todo.id) }
        }
    }
}

#Preview {
    NavigationStack {
        AgendaView()
    }
    .environment(ScheduleStore())
}
