import SwiftUI

struct CalendarScreen: View {
    @Environment(ScheduleStore.self) private var store
    @Binding var month: Date
    @Binding var selectedDate: Date
    /// false: 달력만 화면 가득 (칸에 일정 제목) / true: 달력이 작아지고 아래에 그날 일정
    @Binding var isDayOpen: Bool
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
    /// 주 시작 요일부터 (1 = 일요일 … 7 = 토요일)
    private var weekdayOrder: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }

    var body: some View {
        VStack(spacing: 10) {
            header
            Group {
                weekdayRow
                monthGrid
                    .frame(maxHeight: isDayOpen ? nil : .infinity, alignment: .top)
                    // 아래 목록이 열려도 달력은 줄어들지 않고 제 높이를 지킨다 (점·막대가 잘리지 않게)
                    .fixedSize(horizontal: false, vertical: isDayOpen)
            }
            // 칸 폭이 정해진 달력은 글자를 너무 키우면 넘치므로 큰 글자 설정은 xxLarge까지만 따른다
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            if isDayOpen {
                dayPanel
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, isDayOpen ? 0 : 8)
        .background(Color.appBackground.ignoresSafeArea())
        // 날짜를 고를 때 가벼운 진동
        .sensoryFeedback(.selection, trigger: selectedDate)
    }

    /// 날짜를 누르면 아래에서 올라오는 그날 일정 (위로 스크롤, 아래로 끌거나 ⌄를 누르면 닫힘)
    private var dayPanel: some View {
        VStack(spacing: 0) {
            // 손잡이 + 날짜 제목: 아래로 끌면 닫힘 (목록 스크롤과 겹치지 않게 여기에만)
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color(.systemGray4))
                    .frame(width: 36, height: 5)
                    .padding(.vertical, 6)
                    .accessibilityHidden(true)
                selectedDayHeader
                    .padding(.bottom, 10)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 10).onEnded { value in
                    if value.translation.height > 40 { setDayOpen(false) }
                }
            )
            ScrollView {
                selectedDayList
                    .padding(.bottom, 24)
            }
        }
    }

    private func setDayOpen(_ open: Bool) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) { isDayOpen = open }
    }

    /// 날짜를 누르면: 닫혀 있으면 열고, 열린 채 같은 날을 다시 누르면 닫고, 다른 날이면 그날로
    private func select(_ day: Date) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            if isDayOpen && calendar.isDate(day, inSameDayAs: selectedDate) {
                isDayOpen = false
            } else {
                selectedDate = day
                isDayOpen = true
            }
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
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)   // 버튼이 늘어도 한 줄로

                Button { changeMonth(1) } label: {
                    Image(systemName: "chevron.right").frame(width: 34, height: 44)
                }
                .accessibilityLabel("다음 달")
            }
            .foregroundStyle(Color.brand)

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
            ForEach(weekdayOrder, id: \.self) { weekday in
                Text(Recurrence.weekdayNames[weekday - 1])
                    .font(.caption.weight(.medium))
                    .foregroundStyle(weekday == 1 ? Color.holidayText : weekday == 7 ? Color.saturdayText : Color.inkMuted)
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
                    selectedDate: isDayOpen ? selectedDate : nil,
                    expanded: !isDayOpen,
                    showsLunar: store.preferences.showLunarDates,
                    calendar: calendar,
                    items: { store.items(on: $0) },
                    onSelect: select
                )
                .frame(maxHeight: isDayOpen ? nil : .infinity)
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
            if store.preferences.showLunarDates, let lunar = LunarDate(selectedDate, calendar: calendar) {
                Text(lunar.text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text("일정 \(selectedDayItems.count)개")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                setDayOpen(false)
            } label: {
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color.surfaceMuted))
            }
            .accessibilityLabel("달력 크게 보기")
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
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
        } else {
            VStack(spacing: 8) {
                if let selectedHoliday {
                    HStack(spacing: 10) {
                        Image(systemName: "flag.fill")
                            .font(.footnote)
                        Text(selectedHoliday)
                            .font(.subheadline.weight(.medium))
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
    /// 열려 있을 때만 선택 표시
    let selectedDate: Date?
    /// 달력만 크게 보일 때: 칸이 커지고 점 대신 일정 제목
    var expanded = false
    /// 날짜 아래에 음력 날짜 (설정)
    var showsLunar = false
    let calendar: Calendar
    let items: (Date) -> [DayItem]
    let onSelect: (Date) -> Void

    static let topPadding: CGFloat = 4
    static let numberHeight: CGFloat = 38
    static let lunarHeight: CGFloat = 11
    /// 날짜 숫자(+음력) 자리 높이. 여러 날 막대는 이 아래에 그린다.
    private var numberAreaHeight: CGFloat { Self.numberHeight + (showsLunar ? Self.lunarHeight : 0) }
    static let barHeight: CGFloat = 15
    static let barSpacing: CGFloat = 2

    private var laneCount: Int { (spans.map(\.lane).max() ?? -1) + 1 }
    private var barAreaHeight: CGFloat { CGFloat(laneCount) * (Self.barHeight + Self.barSpacing) }
    /// 큰 달력에서 칸마다 보여 줄 제목 수 (여러 날 막대가 많으면 줄임)
    private var labelLimit: Int { max(1, 3 - laneCount) }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(week.indices, id: \.self) { column in
                if let day = week[column] {
                    let dayItems = items(day)
                    let singleDay = dayItems.filter { !$0.isMultiDay }
                    DayCell(
                        day: day,
                        column: column,
                        isSelected: selectedDate.map { calendar.isDate(day, inSameDayAs: $0) } ?? false,
                        isToday: calendar.isDateInToday(day),
                        holiday: KoreanHolidays.name(on: day, calendar: calendar),
                        // 여러 날 일정은 막대로 그리므로 점에서는 뺀다
                        dotColors: singleDay.prefix(3).map(\.category.mark),
                        itemCount: dayItems.count,
                        barAreaHeight: barAreaHeight,
                        labels: expanded ? singleDay : [],
                        labelLimit: labelLimit,
                        expanded: expanded,
                        lunarText: showsLunar ? LunarDate(day, calendar: calendar)?.shortText : nil,
                        numberAreaHeight: numberAreaHeight,
                        calendar: calendar
                    ) {
                        onSelect(day)
                    }
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxHeight: expanded ? .infinity : nil, alignment: .top)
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
                            y: Self.topPadding + numberAreaHeight + CGFloat(span.lane) * (Self.barHeight + Self.barSpacing)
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
        .fill(span.category.fill)
        .overlay(alignment: .leading) {
            Text(span.title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(span.category.ink)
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
    /// 큰 달력에서 보여 줄 하루 일정 (점 대신 제목)
    var labels: [DayItem] = []
    var labelLimit = 3
    var expanded = false
    /// 음력 날짜 "10.19" (설정을 켰을 때만)
    var lunarText: String? = nil
    var numberAreaHeight: CGFloat = WeekRow.numberHeight
    let calendar: Calendar
    let action: () -> Void

    /// 글자 크기 설정을 따라 커지는 숫자·제목 크기 (달력에서 xxLarge까지)
    @ScaledMetric(relativeTo: .subheadline) private var numberSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption2) private var labelSize: CGFloat = 10

    private var numberColor: Color {
        if isSelected { return .selectionText }
        if isToday { return .todayText }
        // 주 시작 요일과 상관없이 실제 요일로 색을 정한다
        let weekday = calendar.component(.weekday, from: day)
        if weekday == 1 || holiday != nil { return .holidayText }
        if weekday == 7 { return .saturdayText }
        return .primary
    }

    /// 칸 안의 일정 제목들. 넘치면 마지막 줄을 "+n"으로
    private var labelList: some View {
        let overflow = labels.count > labelLimit
        let shown = overflow ? Array(labels.prefix(labelLimit - 1)) : labels
        return VStack(spacing: 2) {
            ForEach(shown) { item in
                Text(item.title)
                    .font(.system(size: labelSize, weight: .medium))
                    .foregroundStyle(item.category.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 3).fill(item.category.fill))
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 1).fill(item.category.mark).frame(width: 2)
                    }
            }
            if overflow {
                Text("+\(labels.count - shown.count)")
                    .font(.system(size: labelSize, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 3)
            }
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    private var accessibilityText: String {
        var parts = [DateText.monthDay.string(from: day)]
        if lunarText != nil, let lunar = LunarDate(day, calendar: calendar) { parts.append(lunar.text) }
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
                VStack(spacing: 0) {
                    Text("\(calendar.component(.day, from: day))")
                        .font(.system(size: numberSize, weight: isSelected || isToday ? .bold : .medium))
                        .foregroundStyle(numberColor)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(circleColor))
                    if let lunarText {
                        Text(lunarText)
                            .font(.system(size: 9))
                            .foregroundStyle(Color.inkMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .frame(height: numberAreaHeight, alignment: .top)

                // 여러 날 일정 막대가 들어갈 자리
                Color.clear.frame(height: barAreaHeight)

                if expanded {
                    labelList
                } else {
                    HStack(spacing: 3) {
                        ForEach(dotColors.indices, id: \.self) { index in
                            Circle().fill(dotColors[index]).frame(width: 5, height: 5)
                        }
                    }
                    .frame(height: 5)
                    .padding(.top, 1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, maxHeight: expanded ? .infinity : nil, alignment: .top)
            .clipped()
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
            Circle().fill(item.category.mark).frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.medium))
                if let location = item.location {
                    Label(location, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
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

            if item.hasAlarm {
                Image(systemName: "alarm")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .accessibilityLabel("알람")
            }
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
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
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
                    .fill(Color.destructive)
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
                .foregroundStyle(filled ? Color.onAction : Color.ink)
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(filled ? Color.action : Color.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(filled ? Color.clear : Color.hairline)
                )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
    }
}

#Preview("달력만") {
    @Previewable @State var month = Date.now
    @Previewable @State var selected = Date.now
    @Previewable @State var isOpen = false
    CalendarScreen(month: $month, selectedDate: $selected, isDayOpen: $isOpen, onMenu: {}, onAdd: {})
        .environment(ScheduleStore())
}
