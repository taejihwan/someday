import SwiftUI

struct CalendarScreen: View {
    @Environment(ScheduleStore.self) private var store
    @Binding var month: Date
    @Binding var selectedDate: Date
    var onMenu: () -> Void
    var onAdd: () -> Void

    private var calendar: Calendar { store.calendar }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
    private let weekdays = ["일", "월", "화", "수", "목", "금", "토"]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                weekdayRow
                monthGrid
                Divider().padding(.vertical, 4)
                selectedDayHeader
                selectedDayList
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    // MARK: - 상단

    private var header: some View {
        HStack {
            SquareIconButton(systemName: "line.3.horizontal", label: "일정 사이드바 열기", action: onMenu)

            Spacer()

            HStack(spacing: 4) {
                Button { changeMonth(-1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("이전 달")

                Text(DateText.month.string(from: month))
                    .font(.title3.bold())

                Button { changeMonth(1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .accessibilityLabel("다음 달")
            }
            .foregroundStyle(.secondary)

            Spacer()

            SquareIconButton(systemName: "plus", label: "새 일정 추가", filled: true, action: onAdd)
        }
        .padding(.top, 8)
    }

    private var weekdayRow: some View {
        LazyVGrid(columns: columns) {
            ForEach(weekdays.indices, id: \.self) { index in
                Text(weekdays[index])
                    .font(.caption.weight(.medium))
                    .foregroundStyle(index == 0 ? Color(hex: 0xC8283F) : index == 6 ? Color.accentBlue : Color.secondary)
            }
        }
    }

    // MARK: - 달력

    private var monthGrid: some View {
        LazyVGrid(columns: columns, spacing: 2) {
            ForEach(Array(calendar.monthGrid(for: month).enumerated()), id: \.offset) { index, day in
                if let day {
                    DayCell(
                        day: day,
                        column: index % 7,
                        isSelected: calendar.isDate(day, inSameDayAs: selectedDate),
                        isToday: calendar.isDateInToday(day),
                        dotColors: store.items(on: day).prefix(3).map(\.category.color),
                        calendar: calendar
                    ) {
                        selectedDate = day
                    }
                } else {
                    Color.clear.frame(height: 52)
                }
            }
        }
    }

    // MARK: - 선택한 날 일정

    private var selectedDayItems: [DayItem] { store.items(on: selectedDate) }

    private var selectedDayHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(DateText.dayTitle.string(from: selectedDate) + (calendar.isDateInToday(selectedDate) ? " · 오늘" : ""))
                .font(.headline)
            Spacer()
            Text("일정 \(selectedDayItems.count)개")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var selectedDayList: some View {
        if selectedDayItems.isEmpty {
            Text("일정이 없어요. 오른쪽 위 + 로 추가해 보세요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
        } else {
            VStack(spacing: 8) {
                ForEach(selectedDayItems) { item in
                    EventRow(item: item)
                }
            }
        }
    }

    private func changeMonth(_ value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: month) {
            month = newMonth
        }
    }
}

// MARK: - 날짜 칸

struct DayCell: View {
    let day: Date
    let column: Int
    let isSelected: Bool
    let isToday: Bool
    let dotColors: [Color]
    let calendar: Calendar
    let action: () -> Void

    private var numberColor: Color {
        if isSelected { return .white }
        if isToday { return .accentBlue }
        if column == 0 { return Color(hex: 0xC8283F) }
        if column == 6 { return .accentBlue }
        return .primary
    }

    private var circleColor: Color {
        if isSelected { return Color(hex: 0x141B2D) }
        if isToday { return Color(hex: 0xE6EDFF) }
        return .clear
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(size: 15, weight: isSelected || isToday ? .bold : .medium))
                    .foregroundStyle(numberColor)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(circleColor))

                HStack(spacing: 3) {
                    ForEach(dotColors.indices, id: \.self) { index in
                        Circle().fill(dotColors[index]).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .top)
            .padding(.top, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(DateText.monthDay.string(from: day)), 일정 \(dotColors.count)개")
    }
}

// MARK: - 일정 한 줄

struct EventRow: View {
    let item: DayItem

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(item.category.color).frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 15, weight: .medium))
                HStack(spacing: 4) {
                    Text(item.category.name)
                    if let repeatText = item.repeatText {
                        Image(systemName: "repeat")
                        Text(repeatText)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text(item.trailing)
                .font(.footnote.weight(.medium))
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
    }
}

// MARK: - 공용 버튼

struct SquareIconButton: View {
    let systemName: String
    let label: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(filled ? Color.white : Color.primary)
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(filled ? Color.accentBlue : Color(.secondarySystemBackground))
                )
        }
        .accessibilityLabel(label)
    }
}

#Preview("달력만") {
    @Previewable @State var month = Date.now
    @Previewable @State var selected = Date.now
    CalendarScreen(month: $month, selectedDate: $selected, onMenu: {}, onAdd: {})
        .environment(ScheduleStore())
}
