import SwiftUI

struct CalendarScreen: View {
    @Environment(ScheduleStore.self) private var store
    @Binding var month: Date
    @Binding var selectedDate: Date
    var onMenu: () -> Void
    var onAdd: () -> Void
    var onEdit: (UUID, Date) -> Void = { _, _ in }
    var onShowPayments: () -> Void = {}
    var onSearch: () -> Void = {}

    /// 스와이프로 지우려는 반복 일정 (이 일정만 / 이후 모두를 물어봄)
    @State private var repeatToDelete: UUID?
    /// 지금 삭제 버튼이 열려 있는 줄
    @State private var openSwipeID: String?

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
                    Image(systemName: "chevron.left").frame(width: 34, height: 44)
                }
                .accessibilityLabel("이전 달")

                Text(DateText.month.string(from: month))
                    .font(.title3.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)   // 버튼이 늘어도 한 줄로

                Button { changeMonth(1) } label: {
                    Image(systemName: "chevron.right").frame(width: 34, height: 44)
                }
                .accessibilityLabel("다음 달")
            }
            .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 8) {
                SquareIconButton(systemName: "magnifyingglass", label: "일정 검색", action: onSearch)
                SquareIconButton(systemName: "plus", label: "새 일정 추가", filled: true, action: onAdd)
            }
        }
        .padding(.top, 8)
    }

    private var weekdayRow: some View {
        LazyVGrid(columns: columns) {
            ForEach(weekdays.indices, id: \.self) { index in
                Text(weekdays[index])
                    .font(.caption.weight(.medium))
                    .foregroundStyle(index == 0 ? Color.holidayText : index == 6 ? Color.accentBlue : Color.secondary)
            }
        }
    }

    // MARK: - 달력

    private var monthGrid: some View {
        let cells = calendar.monthGrid(for: month)
        let weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        return VStack(spacing: 2) {
            ForEach(weeks.indices, id: \.self) { index in
                WeekRow(
                    week: weeks[index],
                    spans: store.weekSpans(week: weeks[index]),
                    selectedDate: selectedDate,
                    calendar: calendar,
                    items: { store.items(on: $0) },
                    onSelect: { selectedDate = $0 }
                )
            }
        }
    }

    // MARK: - 선택한 날 일정

    private var selectedDayItems: [DayItem] { store.items(on: selectedDate) }

    private var selectedHoliday: String? { KoreanHolidays.name(on: selectedDate, calendar: calendar) }

    private var selectedDayHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(DateText.dayTitle.string(from: selectedDate) + (calendar.isDateInToday(selectedDate) ? " · 오늘" : ""))
                .font(.headline)
            if let selectedHoliday {
                Text(selectedHoliday)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.holidayText)
            }
            Spacer()
            Text("일정 \(selectedDayItems.count)개")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var selectedDayList: some View {
        if selectedDayItems.isEmpty && selectedHoliday == nil {
            Text("일정이 없어요. 오른쪽 위 + 로 추가해 보세요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
        } else {
            VStack(spacing: 8) {
                if let selectedHoliday {
                    HStack(spacing: 10) {
                        Image(systemName: "flag.fill")
                            .font(.footnote)
                        Text(selectedHoliday)
                            .font(.system(size: 15, weight: .medium))
                        Spacer()
                        Text("공휴일").font(.footnote.weight(.medium))
                    }
                    .foregroundStyle(Color.holidayText)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.holidayText.opacity(0.1)))
                    .accessibilityElement(children: .combine)
                }

                ForEach(selectedDayItems) { item in
                    if let eventID = item.eventID {
                        SwipeToDeleteRow(id: item.id, openID: $openSwipeID, onDelete: { delete(eventID) }) {
                            EventRow(item: item, showsChevron: true)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            // 삭제 버튼이 열려 있으면 먼저 닫는다
                            if openSwipeID != nil {
                                withAnimation { openSwipeID = nil }
                            } else {
                                onEdit(eventID, selectedDate)
                            }
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("눌러서 수정")
                    } else {
                        // 결제는 결제일 화면에서 관리
                        EventRow(item: item, showsChevron: true)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: onShowPayments)
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }
            .onChange(of: selectedDate) { openSwipeID = nil }
            .confirmationDialog(
                "반복 일정을 삭제할까요?",
                isPresented: Binding(get: { repeatToDelete != nil }, set: { if !$0 { repeatToDelete = nil } }),
                titleVisibility: .visible,
                presenting: repeatToDelete
            ) { eventID in
                Button("이 일정만 삭제", role: .destructive) {
                    withAnimation { store.delete(eventID: eventID, on: selectedDate, scope: .thisOnly) }
                }
                Button("이후 일정 모두 삭제", role: .destructive) {
                    withAnimation { store.delete(eventID: eventID, on: selectedDate, scope: .thisAndFollowing) }
                }
                Button("취소", role: .cancel) {}
            }
        }
    }

    private func delete(_ eventID: UUID) {
        openSwipeID = nil
        if store.event(id: eventID)?.isRepeating == true {
            repeatToDelete = eventID
        } else {
            withAnimation { store.delete(eventID: eventID, on: selectedDate, scope: .thisAndFollowing) }
        }
    }

    private func changeMonth(_ value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: month) {
            month = newMonth
        }
    }
}

// MARK: - 한 주 줄

/// 달력 한 주: 날짜 칸 7개 + 그 위에 이어서 그리는 여러 날 일정 막대
struct WeekRow: View {
    let week: [Date?]
    let spans: [WeekSpan]
    let selectedDate: Date
    let calendar: Calendar
    let items: (Date) -> [DayItem]
    let onSelect: (Date) -> Void

    static let topPadding: CGFloat = 4
    static let numberHeight: CGFloat = 38
    static let barHeight: CGFloat = 15
    static let barSpacing: CGFloat = 2

    private var laneCount: Int { (spans.map(\.lane).max() ?? -1) + 1 }
    private var barAreaHeight: CGFloat { CGFloat(laneCount) * (Self.barHeight + Self.barSpacing) }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(week.indices, id: \.self) { column in
                if let day = week[column] {
                    let dayItems = items(day)
                    DayCell(
                        day: day,
                        column: column,
                        isSelected: calendar.isDate(day, inSameDayAs: selectedDate),
                        isToday: calendar.isDateInToday(day),
                        holiday: KoreanHolidays.name(on: day, calendar: calendar),
                        // 여러 날 일정은 막대로 그리므로 점에서는 뺀다
                        dotColors: dayItems.filter { !$0.isMultiDay }.prefix(3).map(\.category.color),
                        itemCount: dayItems.count,
                        barAreaHeight: barAreaHeight,
                        calendar: calendar
                    ) {
                        onSelect(day)
                    }
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }
            }
        }
        .overlay(alignment: .topLeading) {
            GeometryReader { proxy in
                let columnWidth = proxy.size.width / 7
                ForEach(spans) { span in
                    SpanBar(span: span)
                        .frame(
                            width: columnWidth * CGFloat(span.endColumn - span.startColumn + 1)
                                - (span.continuesBefore ? 0 : 2) - (span.continuesAfter ? 0 : 2),
                            height: Self.barHeight
                        )
                        .offset(
                            x: columnWidth * CGFloat(span.startColumn) + (span.continuesBefore ? 0 : 2),
                            y: Self.topPadding + Self.numberHeight + CGFloat(span.lane) * (Self.barHeight + Self.barSpacing)
                        )
                }
            }
            .allowsHitTesting(false)   // 막대를 눌러도 아래 날짜가 선택되도록
            .accessibilityHidden(true)
        }
    }
}

/// 여러 날 일정 막대. 앞뒤 주로 이어지는 쪽은 모서리를 각지게 해서 이어져 보이게 한다.
struct SpanBar: View {
    let span: WeekSpan

    var body: some View {
        let radius: CGFloat = 4
        UnevenRoundedRectangle(
            topLeadingRadius: span.continuesBefore ? 0 : radius,
            bottomLeadingRadius: span.continuesBefore ? 0 : radius,
            bottomTrailingRadius: span.continuesAfter ? 0 : radius,
            topTrailingRadius: span.continuesAfter ? 0 : radius
        )
        .fill(span.category.color)
        .overlay(alignment: .leading) {
            Text(span.title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 4)
        }
        .clipped()
    }
}

// MARK: - 날짜 칸

struct DayCell: View {
    let day: Date
    let column: Int
    let isSelected: Bool
    let isToday: Bool
    var holiday: String? = nil
    let dotColors: [Color]
    var itemCount = 0
    var barAreaHeight: CGFloat = 0
    let calendar: Calendar
    let action: () -> Void

    private var numberColor: Color {
        if isSelected { return .selectionText }
        if isToday { return .todayText }
        if column == 0 || holiday != nil { return .holidayText }
        if column == 6 { return .accentBlue }
        return .primary
    }

    private var accessibilityText: String {
        var parts = [DateText.monthDay.string(from: day)]
        if let holiday { parts.append(holiday) }
        parts.append("일정 \(itemCount)개")
        return parts.joined(separator: ", ")
    }

    private var circleColor: Color {
        if isSelected { return .selectionFill }
        if isToday { return .todayFill }
        return .clear
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(size: 15, weight: isSelected || isToday ? .bold : .medium))
                    .foregroundStyle(numberColor)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(circleColor))
                    .frame(height: WeekRow.numberHeight, alignment: .top)

                // 여러 날 일정 막대가 들어갈 자리
                Color.clear.frame(height: barAreaHeight)

                HStack(spacing: 3) {
                    ForEach(dotColors.indices, id: \.self) { index in
                        Circle().fill(dotColors[index]).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
                .padding(.top, 1)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .top)
            .padding(.top, WeekRow.topPadding)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
    }
}

// MARK: - 일정 한 줄

struct EventRow: View {
    let item: DayItem
    var showsChevron = false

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
                    if let spanText = item.spanText {
                        Image(systemName: "arrow.left.and.right")
                        Text(spanText)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text(item.trailing)
                .font(.footnote.weight(.medium))

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
    }
}

// MARK: - 스와이프 삭제

/// 왼쪽에서 오른쪽으로 밀면 왼쪽에 삭제 버튼이 나오는 줄.
/// 조금 밀면 버튼이 열린 채 멈추고, 끝까지 길게 밀면 바로 삭제한다.
struct SwipeToDeleteRow<Content: View>: View {
    let id: String
    @Binding var openID: String?
    let onDelete: () -> Void
    @ViewBuilder let content: Content

    @State private var dragX: CGFloat = 0
    @State private var isHorizontal: Bool?

    private let buttonWidth: CGFloat = 84
    private let fullSwipe: CGFloat = 200
    private var isOpen: Bool { openID == id }
    private var offset: CGFloat { max(0, (isOpen ? buttonWidth : 0) + dragX) }

    var body: some View {
        content
            .offset(x: offset)
            .background(alignment: .leading) {
                // 밀면 드러나는 빨간 삭제 영역 (줄과 같은 크기)
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: 0xD2364B))
                    .overlay(alignment: .leading) {
                        Button(action: onDelete) {
                            VStack(spacing: 2) {
                                Image(systemName: "trash")
                                Text("삭제").font(.caption.bold())
                            }
                            .foregroundStyle(.white)
                            .frame(width: max(buttonWidth, offset))
                            .frame(maxHeight: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .opacity(offset > 0 ? 1 : 0)
            }
            .simultaneousGesture(dragGesture)
            .accessibilityAction(named: "삭제", onDelete)
            .onChange(of: openID) { _, newValue in
                if newValue != id { dragX = 0 }
            }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                // 처음 움직인 방향으로 가로/세로를 정한다 (세로면 스크롤에 맡김)
                if isHorizontal == nil {
                    isHorizontal = abs(value.translation.width) > abs(value.translation.height)
                }
                guard isHorizontal == true else { return }
                if openID != nil && !isOpen { openID = nil }   // 다른 줄이 열려 있으면 닫기
                dragX = value.translation.width
            }
            .onEnded { value in
                defer { isHorizontal = nil }
                guard isHorizontal == true else { return }
                let total = (isOpen ? buttonWidth : 0) + value.translation.width
                withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
                    dragX = 0
                    if total > fullSwipe {
                        openID = nil
                        onDelete()
                    } else if total > buttonWidth * 0.5 {
                        openID = id
                    } else {
                        openID = nil
                    }
                }
            }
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
