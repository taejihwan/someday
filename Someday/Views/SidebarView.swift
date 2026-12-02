import SwiftUI

struct SidebarView: View {
    @Environment(ScheduleStore.self) private var store
    let today: Date
    var onSelectDay: (Date) -> Void
    var onShowPayments: () -> Void
    var onAdd: () -> Void
    var onClose: () -> Void
    var onManageCategories: () -> Void = {}
    var onNavigate: (ContentView.Route) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    menuSection
                    paymentSection
                    categorySection
                    upcomingSection
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
            }

            Divider()

            Button(action: onAdd) {
                Label("새 일정 추가", systemImage: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.accentBlue))
            }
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
            menuRow("오늘 · 이번 주", systemImage: "sun.max", route: .agenda)
            menuRow("할 일", systemImage: "checklist", badge: openTodos > 0 ? "\(openTodos)" : nil, route: .todos)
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
                    .foregroundStyle(Color.accentBlue)
                    .frame(width: 24)
                Text(title).font(.system(size: 15))
                Spacer()
                if let badge {
                    Text(badge)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.accentBlue))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
            }
        }
    }

    // MARK: - 카테고리 (체크 해제하면 숨김)

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                SectionTitle("카테고리")
                Spacer()
                Button("편집", action: onManageCategories)
                    .font(.footnote.weight(.medium))
                    .accessibilityLabel("카테고리 편집")
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

            ForEach(store.allCategories) { category in
                let isOn = store.isVisible(category.id)
                Button {
                    store.toggle(category.id)
                } label: {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isOn ? category.color : .clear)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(category.color, lineWidth: 2))
                            .overlay {
                                if isOn {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .heavy))
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(width: 20, height: 20)
                        Text(category.name).font(.system(size: 15))
                        Spacer()
                        Text("\(store.count(of: category, inMonthOf: today))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // MARK: - 다가오는 일정

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("다가오는 일정").padding(.horizontal, 8)

            ForEach(store.upcoming(from: today)) { group in
                let isToday = store.calendar.isDateInToday(group.date)
                VStack(alignment: .leading, spacing: 4) {
                    Text(DateText.short.string(from: group.date) + (isToday ? " · 오늘" : ""))
                        .font(.footnote.bold())
                        .foregroundStyle(isToday ? Color.accentBlue : .primary)
                        .padding(.horizontal, 8)

                    ForEach(group.items) { item in
                        Button {
                            onSelectDay(group.date)
                        } label: {
                            HStack(spacing: 10) {
                                Circle().fill(item.category.color).frame(width: 8, height: 8)
                                Text(item.title).font(.subheadline).lineLimit(1)
                                Spacer(minLength: 4)
                                if item.repeatText != nil {
                                    Image(systemName: "repeat")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityLabel("반복")
                                }
                                if item.isMultiDay {
                                    Image(systemName: "arrow.left.and.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityLabel("여러 날 일정")
                                }
                                Text(item.trailing).font(.caption).foregroundStyle(.secondary)
                            }
                            .padding(8)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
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
    SidebarView(today: .now, onSelectDay: { _ in }, onShowPayments: {}, onAdd: {}, onClose: {})
        .frame(width: 304)
        .environment(ScheduleStore())
}
