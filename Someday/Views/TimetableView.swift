import SwiftUI

/// 주간 시간표: 시각이 있는 일정을 요일 × 시간 칸에 놓는다 (수업 시간표처럼)
/// - 위 줄은 하루 종일·여러 날 일정
/// - 일정을 누르면 그 회차를 고친다, 화살표·좌우로 밀기로 주를 넘긴다
struct TimetableView: View {
    @Environment(ScheduleStore.self) private var store
    var onEdit: (UUID, Date) -> Void = { _, _ in }

    @State private var anchor = Date.now
    /// 학기 시간표 등록 화면 (스크린샷 모드 `-screen semester`면 열린 채로 시작)
    @State private var showSemester = DebugLaunch.screen == .semester

    private var calendar: Calendar { store.calendar }
    private let hourHeight: CGFloat = 52
    private let timeColumnWidth: CGFloat = 34

    private var week: [Date] { store.week(containing: anchor) }
    private var blocks: [TimetableBlock] { store.timetableBlocks(week: week) }

    /// 보여 줄 시간 범위: 기본 8시~19시, 일정이 그 밖에 있으면 넓힌다
    private var hourRange: Range<Int> {
        let first = blocks.map { $0.startMinute / 60 }.min() ?? 8
        let last = blocks.map { ($0.endMinute + 59) / 60 }.max() ?? 19
        return min(8, first)..<max(19, last)
    }

    var body: some View {
        VStack(spacing: 0) {
            weekHeader
            dayHeader
            allDayRow
            Divider()
            ScrollView {
                grid
                    .padding(.bottom, 16)
            }
            .overlay(alignment: .top) {
                if blocks.isEmpty { emptyCard }
            }
        }
        .background(Color.appBackground)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // 칸이 좁아서 아주 큰 글자는 제한
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                    moveWeek(value.translation.width < 0 ? 1 : -1)
                }
        )
        .navigationTitle("시간표")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSemester = true } label: {
                    Image(systemName: "calendar.badge.plus")
                }
                .accessibilityLabel("학기 시간표 등록")
            }
        }
        .sheet(isPresented: $showSemester) {
            SemesterSetupView(plan: DebugLaunch.screen == .semester ? .sample(store: store) : .initial(store: store)) { start in
                // 학기가 아직 시작 전이면 첫 주로, 이미 시작했으면 이번 주 그대로
                if start > .now { anchor = start }
            }
            .environment(store)
        }
    }

    /// 이번 주에 시간 있는 일정이 없을 때: 학기 시간표 등록으로 안내
    private var emptyCard: some View {
        VStack(spacing: 10) {
            Text("이번 주에는 시간표에 넣을 일정이 없어요")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
            Button { showSemester = true } label: {
                Label("학기 시간표 등록", systemImage: "calendar.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.onBrandFill)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Color.brandFill))
            }
            .buttonStyle(.pressable)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
        .padding(.horizontal, 24)
        .padding(.top, 60)
    }

    // MARK: - 위쪽

    private var weekHeader: some View {
        HStack {
            Button { moveWeek(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("지난주")
            Spacer()
            Text(weekTitle)
                .font(.headline)
            Spacer()
            Button { moveWeek(1) } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .accessibilityLabel("다음 주")
        }
        .overlay(alignment: .trailing) {
            if !week.contains(where: { calendar.isDateInToday($0) }) {
                Button("이번 주") { withAnimation { anchor = .now } }
                    .font(.footnote.weight(.semibold))
                    .padding(.trailing, 48)
            }
        }
        .foregroundStyle(Color.brand)
        .padding(.horizontal, 4)
    }

    private var weekTitle: String {
        guard let first = week.first, let last = week.last else { return "" }
        let sameMonth = calendar.isDate(first, equalTo: last, toGranularity: .month)
        let end = sameMonth ? "\(calendar.component(.day, from: last))일" : DateText.monthDay.string(from: last)
        return "\(DateText.monthDay.string(from: first)) – \(end)"
    }

    private var dayHeader: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: timeColumnWidth, height: 1)   // 높이를 주지 않으면 세로로 늘어난다
            ForEach(week, id: \.self) { day in
                let isToday = calendar.isDateInToday(day)
                VStack(spacing: 2) {
                    Text(DateText.weekday.string(from: day))
                        .font(.caption2)
                        .foregroundStyle(weekdayColor(day))
                    Text("\(calendar.component(.day, from: day))")
                        .font(.subheadline.weight(isToday ? .bold : .medium))
                        .foregroundStyle(isToday ? Color.todayText : weekdayColor(day))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(isToday ? Color.todayFill : .clear))
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 4)
    }

    private func weekdayColor(_ day: Date) -> Color {
        let weekday = calendar.component(.weekday, from: day)
        if weekday == 1 || KoreanHolidays.name(on: day, calendar: calendar) != nil { return .holidayText }
        if weekday == 7 { return .saturdayText }
        return .inkMuted
    }

    /// 하루 종일·여러 날 일정 (요일마다 최대 2개 + 남은 수)
    @ViewBuilder
    private var allDayRow: some View {
        let perDay = week.map { store.allDayEvents(on: $0) }
        if perDay.contains(where: { !$0.isEmpty }) {
            HStack(alignment: .top, spacing: 0) {
                Text("종일")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: timeColumnWidth)
                ForEach(week.indices, id: \.self) { index in
                    VStack(spacing: 2) {
                        ForEach(perDay[index].prefix(2), id: \.id) { event in
                            let category = store.category(id: event.categoryID)
                            Button { onEdit(event.id, week[index]) } label: {
                                Text(event.title)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(category.ink)
                                    .lineLimit(1)
                                    .padding(.horizontal, 2)
                                    .frame(maxWidth: .infinity, minHeight: 16)
                                    .background(RoundedRectangle(cornerRadius: 3).fill(category.fill))
                            }
                            .buttonStyle(.plain)
                        }
                        if perDay[index].count > 2 {
                            Text("+\(perDay[index].count - 2)")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 1)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 4)
        }
    }

    // MARK: - 시간 칸

    private var grid: some View {
        let hours = Array(hourRange)
        let height = CGFloat(hours.count) * hourHeight
        return HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                ForEach(hours, id: \.self) { hour in
                    Text("\(hour)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: timeColumnWidth, height: hourHeight, alignment: .top)
                        .offset(y: -6)
                }
            }
            GeometryReader { proxy in
                let columnWidth = proxy.size.width / 7
                ZStack(alignment: .topLeading) {
                    // 시간 줄, 오늘 칸 바탕
                    ForEach(hours.indices, id: \.self) { index in
                        Rectangle().fill(Color.hairline)
                            .frame(height: 0.5)
                            .offset(y: CGFloat(index) * hourHeight)
                    }
                    if let todayColumn = week.firstIndex(where: { calendar.isDateInToday($0) }) {
                        Rectangle().fill(Color.todayFill.opacity(0.5))
                            .frame(width: columnWidth, height: height)
                            .offset(x: CGFloat(todayColumn) * columnWidth)
                    }
                    ForEach(blocks) { block in
                        blockView(block, columnWidth: columnWidth)
                    }
                    nowLine(columnWidth: columnWidth)
                }
            }
            .frame(height: height)
        }
        .padding(.trailing, 4)
        .padding(.top, 8)
    }

    private func blockView(_ block: TimetableBlock, columnWidth: CGFloat) -> some View {
        let startOffset = CGFloat(block.startMinute - hourRange.lowerBound * 60) / 60 * hourHeight
        let blockHeight = max(18, CGFloat(block.endMinute - block.startMinute) / 60 * hourHeight)
        let laneWidth = columnWidth / CGFloat(block.laneCount)
        return Button { onEdit(block.eventID, block.day) } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(block.title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(block.category.ink)
                    .lineLimit(blockHeight > 40 ? 3 : 1)
                if !block.location.isEmpty && blockHeight > 44 {
                    Text(block.location)
                        .font(.system(size: 9))
                        .foregroundStyle(block.category.ink.opacity(0.8))
                        .lineLimit(1)
                }
            }
            .padding(3)
            .frame(width: laneWidth - 2, height: blockHeight - 2, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 4).fill(block.category.fill))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1).fill(block.category.mark).frame(width: 2)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .offset(x: CGFloat(block.column) * columnWidth + CGFloat(block.lane) * laneWidth + 1, y: startOffset + 1)
        .accessibilityLabel("\(DateText.short.string(from: block.day)) \(timeText(block.startMinute))부터 \(block.title)")
    }

    /// 지금 시각 줄 (이번 주를 볼 때만)
    @ViewBuilder
    private func nowLine(columnWidth: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            if let column = week.firstIndex(where: { calendar.isDate($0, inSameDayAs: context.date) }) {
                let parts = calendar.dateComponents([.hour, .minute], from: context.date)
                let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                if hourRange.contains(minute / 60) {
                    Rectangle().fill(Color.destructive)
                        .frame(width: columnWidth, height: 1.5)
                        .offset(x: CGFloat(column) * columnWidth,
                                y: CGFloat(minute - hourRange.lowerBound * 60) / 60 * hourHeight)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private func timeText(_ minute: Int) -> String {
        String(format: "%d:%02d", minute / 60, minute % 60)
    }

    private func moveWeek(_ amount: Int) {
        guard let next = calendar.date(byAdding: .weekOfYear, value: amount, to: anchor) else { return }
        withAnimation(.easeInOut(duration: 0.2)) { anchor = next }
    }
}
