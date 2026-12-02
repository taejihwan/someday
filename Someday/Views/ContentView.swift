import SwiftUI

/// 캘린더 + 왼쪽 사이드바(드로어)
/// - 화면 왼쪽 가장자리에서 오른쪽으로 스와이프하면 열림
/// - 사이드바를 왼쪽으로 밀거나 바깥을 누르면 닫힘
struct ContentView: View {
    @Environment(ScheduleStore.self) private var store

    @State private var month = Date.now
    @State private var selectedDate = Date.now
    @State private var isSidebarOpen = false
    @State private var dragX: CGFloat = 0
    @State private var showAddSheet = false
    @State private var showPayments = false
    @State private var editTarget: EditTarget?
    @State private var showCategories = false
    @State private var paymentsTab: PaymentsView.Tab = .status

    /// 수정할 일정과 누른 날짜
    struct EditTarget: Identifiable {
        let eventID: UUID
        let day: Date
        var id: UUID { eventID }
    }

    private let sidebarWidth: CGFloat = 304
    private let edgeWidth: CGFloat = 16

    /// 사이드바 x 위치: -sidebarWidth(닫힘) ~ 0(열림)
    private var sidebarX: CGFloat {
        let base = isSidebarOpen ? 0 : -sidebarWidth
        return min(0, max(-sidebarWidth, base + dragX))
    }

    /// 0(닫힘) ~ 1(열림)
    private var openRatio: CGFloat { (sidebarX + sidebarWidth) / sidebarWidth }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .leading) {
                CalendarScreen(
                    month: $month,
                    selectedDate: $selectedDate,
                    onMenu: { setSidebar(open: true) },
                    onAdd: { showAddSheet = true },
                    onEdit: { eventID, day in editTarget = EditTarget(eventID: eventID, day: day) },
                    onShowPayments: { showPayments = true }
                )

                // 왼쪽 가장자리 스와이프 영역
                if !isSidebarOpen {
                    Color.clear
                        .frame(width: edgeWidth)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(openGesture)
                        .accessibilityHidden(true)
                }

                // 어두운 배경
                Color.black
                    .opacity(0.38 * openRatio)
                    .ignoresSafeArea()
                    .allowsHitTesting(openRatio > 0)
                    .onTapGesture { setSidebar(open: false) }
                    .accessibilityHidden(true)

                SidebarView(
                    today: .now,
                    onSelectDay: { day in
                        selectedDate = day
                        month = day
                        setSidebar(open: false)
                    },
                    onShowPayments: {
                        setSidebar(open: false)
                        showPayments = true
                    },
                    onAdd: {
                        setSidebar(open: false)
                        showAddSheet = true
                    },
                    onClose: { setSidebar(open: false) },
                    onManageCategories: {
                        setSidebar(open: false)
                        showCategories = true
                    }
                )
                .frame(width: sidebarWidth)
                .frame(maxHeight: .infinity)
                .background(Color(.systemBackground).ignoresSafeArea())
                .shadow(color: .black.opacity(0.18 * openRatio), radius: 16, x: 8)
                .offset(x: sidebarX)
                .gesture(closeGesture)
                .accessibilityHidden(!isSidebarOpen)
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear(perform: openDebugScreen)
            .navigationDestination(isPresented: $showPayments) {
                PaymentsView(initialTab: paymentsTab)
                    .environment(store)
            }
            .sheet(isPresented: $showAddSheet) {
                EventEditorSheet(initialDate: selectedDate, calendar: store.calendar) { savedDate in
                    selectedDate = savedDate
                    month = savedDate
                }
                .environment(store)
            }
            .sheet(isPresented: $showCategories) {
                CategoryManagerView()
                    .environment(store)
            }
            .sheet(item: $editTarget) { target in
                if let event = store.event(id: target.eventID) {
                    EventEditorSheet(editing: event, on: target.day, calendar: store.calendar) { savedDate in
                        selectedDate = savedDate
                        month = savedDate
                    }
                    .environment(store)
                }
            }
        }
    }

    // MARK: - 제스처

    private var openGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                dragX = max(0, value.translation.width)
            }
            .onEnded { value in
                let shouldOpen = value.translation.width > sidebarWidth * 0.3
                    || value.predictedEndTranslation.width > sidebarWidth * 0.6
                setSidebar(open: shouldOpen)
            }
    }

    private var closeGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                dragX = min(0, value.translation.width)
            }
            .onEnded { value in
                let shouldClose = value.translation.width < -sidebarWidth * 0.3
                    || value.predictedEndTranslation.width < -sidebarWidth * 0.6
                setSidebar(open: !shouldClose)
            }
    }

    /// `-screen` 실행 옵션으로 원하는 화면을 연 채 시작 (DebugLaunch 참고)
    private func openDebugScreen() {
        switch DebugLaunch.screen {
        case .sidebar: isSidebarOpen = true
        case .add: showAddSheet = true
        case .payments: showPayments = true
        case .paymentsManage:
            paymentsTab = .manage
            showPayments = true
        case .categories: showCategories = true
        case .holiday:
            // 다음 대체공휴일이 있는 달 (설날·추석 연휴와 대체공휴일을 함께 보기 좋음)
            let calendar = store.calendar
            if let day = (1...400).lazy
                .compactMap({ calendar.date(byAdding: .day, value: $0, to: .now) })
                .first(where: { KoreanHolidays.holidays(on: $0, calendar: calendar).contains(where: \.isSubstitute) }) {
                selectedDate = day
                month = day
            }
        case .edit:
            if let eventID = store.items(on: .now).compactMap(\.eventID).first {
                editTarget = EditTarget(eventID: eventID, day: .now)
            }
        case .calendar, nil: break
        }
    }

    private func setSidebar(open: Bool) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
            isSidebarOpen = open
            dragX = 0
        }
    }
}

#Preview("캘린더") {
    ContentView()
        .environment(ScheduleStore())
}

#Preview("캘린더 · 다크") {
    ContentView()
        .environment(ScheduleStore())
        .preferredColorScheme(.dark)
}
