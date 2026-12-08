import SwiftUI

struct SidebarView: View {
    @Environment(ScheduleStore.self) private var store
    let today: Date
    var onSelectDay: (Date) -> Void
    var onShowPayments: () -> Void
    var onAdd: () -> Void
    var onClose: () -> Void
    var onNavigate: (ContentView.Route) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    menuSection
                    dDaySection
                    weekTodoSection
                    paymentSection
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
            }

            Divider()

            Button(action: onAdd) {
                Label("새 일정 추가", systemImage: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.onAction)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.action))
            }
            .buttonStyle(.pressable)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    // MARK: - 헤더

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("내 일정").font(.title2.bold())
                Text("이번 달 일정 \(store.visibleCount(inMonthOf: today))개")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("사이드바 닫기")
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    // MARK: - 메뉴

    private var menuSection: some View {
        let openTodos = store.todos.filter { !$0.isDone }.count
        return VStack(spacing: 2) {
            menuRow("할 일", systemImage: "checklist", badge: openTodos > 0 ? "\(openTodos)" : nil, route: .todos)
            menuRow("시간표", systemImage: "tablecells", route: .timetable)
            menuRow("검색", systemImage: "magnifyingglass", route: .search)
            menuRow("설정", systemImage: "gearshape", route: .settings)
        }
    }

    private func menuRow(_ title: String, systemImage: String, badge: String? = nil, route: ContentView.Route) -> some View {
        Button {
            onNavigate(route)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.brand)
                    .frame(width: 24)
                Text(title).font(.system(size: 15))
                Spacer()
                if let badge {
                    Text(badge)
                        .font(.caption.bold())
                        .foregroundStyle(Color.onBrandFill)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.brandFill))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }

    // MARK: - 고정한 D-day

    /// 일정 편집에서 "사이드바에 D-day 고정"을 켠 일정들 (없으면 숨김)
    @ViewBuilder
    private var dDaySection: some View {
        let entries = store.pinnedDDays(today: today)
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle("D-day").padding(.horizontal, 8)
                ForEach(entries) { entry in
                    Button {
                        onSelectDay(entry.date)
                    } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(store.category(id: entry.event.categoryID).mark)
                                .frame(width: 4, height: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.event.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.ink)
                                    .lineLimit(1)
                                Text(dDayDateText(entry))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text(entry.text)
                                .font(.subheadline.bold())
                                .foregroundStyle(entry.days == 0 ? Color.holidayText : Color.brand)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(entry.event.title), \(entry.text)")
                }
            }
        }
    }

    /// "12월 25일 (금)" + 음력 반복이면 음력 날짜도
    private func dDayDateText(_ entry: DDayEntry) -> String {
        var text = DateText.short.string(from: entry.date)
        if entry.event.repeatRule.recurrence?.lunar == true, let lunar = LunarDate(entry.date, calendar: store.calendar) {
            text += " · \(lunar.text)"
        }
        return text
    }

    // MARK: - 이번 주 할 일 (D-day)

    /// 이번 주(토요일)까지 마감인 안 한 할 일, 마감 지난 것 포함
    private var weekTodoSection: some View {
        let todos = store.weekTodos(today: today)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                SectionTitle("이번 주 할 일")
                Spacer()
                Button("전체 보기") { onNavigate(.todos) }
                    .font(.footnote.weight(.medium))
            }
            .padding(.horizontal, 8)

            if todos.isEmpty {
                Text("이번 주 마감인 할 일이 없어요")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
            }
            ForEach(todos) { todo in
                let dDay = store.dDay(of: todo, today: today) ?? 0
                HStack(spacing: 10) {
                    Button {
                        withAnimation { store.toggleTodo(id: todo.id) }
                    } label: {
                        Image(systemName: "circle")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 36)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(todo.title) 완료")
                    .sensoryFeedback(.success, trigger: todo.isDone)

                    Text(todo.title)
                        .font(.subheadline)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(TodoItem.dDayText(dDay))
                        .font(.footnote.bold())
                        .foregroundStyle(dDay <= 0 ? Color.holidayText : dDay <= 2 ? Color.warningText : .secondary)
                }
                .padding(.horizontal, 8)
            }
        }
    }

    // MARK: - 결제 예정

    private var paymentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle("결제 예정")
                Spacer()
                Button("전체 보기", action: onShowPayments)
                    .font(.footnote.weight(.medium))
            }
            .padding(.horizontal, 8)

            ForEach(store.paymentEntries(today: today).prefix(3)) { entry in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(entry.payment.name).font(.subheadline.weight(.medium))
                        Spacer()
                        Text(entry.status.dDayText)
                            .font(.footnote.bold())
                            .foregroundStyle(entry.status.textColor)
                    }
                    ProgressBar(progress: entry.status.progress, color: entry.status.barColor, height: 6)
                        .accessibilityLabel("결제 주기의 \(Int(entry.status.progress * 100))% 지남, \(entry.status.leftText)")
                    Text("\(entry.payment.cycleText) · \(entry.payment.amountText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
            }
        }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(.secondary)
    }
}

/// 남은 기간 막대 그래프
struct ProgressBar: View {
    let progress: Double
    let color: Color
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.systemGray5))
                Capsule()
                    .fill(color)
                    .frame(width: geometry.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.4), value: progress)
    }
}

#Preview("사이드바") {
    SidebarView(today: .now, onSelectDay: { _ in }, onShowPayments: {}, onAdd: {}, onClose: {}, onNavigate: { _ in })
        .frame(width: 304)
        .environment(ScheduleStore())
}
