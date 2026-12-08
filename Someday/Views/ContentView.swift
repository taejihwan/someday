import SwiftUI

/// 캘린더 + 왼쪽 사이드바(드로어)
/// - 화면 왼쪽 가장자리에서 오른쪽으로 스와이프하면 열림
/// - 사이드바를 왼쪽으로 밀거나 바깥을 누르면 닫힘
struct ContentView: View {
    @Environment(ScheduleStore.self) private var store

    @State private var month = Date.now
    @State private var selectedDate = Date.now
    /// 날짜를 눌러 그날 일정이 아래에 열려 있는지 (처음엔 달력만 크게)
    @State private var isDayOpen = false
    @State private var isSidebarOpen = false
    @State private var dragX: CGFloat = 0
    @State private var showAddSheet = false
    @State private var path: [Route] = []
    @State private var editTarget: EditTarget?
    @State private var showCategories = false
    /// 스크린샷용: 알람 소리 고르기 화면
    @State private var showSounds = false
    @State private var debugSoundID = AlarmSoundLibrary.defaultID

    /// 캘린더에서 들어가는 화면들
    enum Route: Hashable {
        case payments(PaymentsView.Tab)
        case todos
        case timetable
        case search
        case settings
    }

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
        NavigationStack(path: $path) {
            ZStack(alignment: .leading) {
                CalendarScreen(
                    month: $month,
                    selectedDate: $selectedDate,
                    isDayOpen: $isDayOpen,
                    onMenu: { setSidebar(open: true) },
                    onAdd: { showAddSheet = true },
                    onEdit: { eventID, day in editTarget = EditTarget(eventID: eventID, day: day) },
                    onShowPayments: { path.append(.payments(.status)) },
                    onSearch: { path.append(.search) }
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
                        showDay(day)
                        setSidebar(open: false)
                    },
                    onShowPayments: {
                        setSidebar(open: false)
                        path.append(.payments(.status))
                    },
                    onAdd: {
                        setSidebar(open: false)
                        showAddSheet = true
                    },
                    onClose: { setSidebar(open: false) },
                    onNavigate: { route in
                        setSidebar(open: false)
                        path.append(route)
                    }
                )
                .frame(width: sidebarWidth)
                .frame(maxHeight: .infinity)
                .background(Color.appBackground.ignoresSafeArea())
                .shadow(color: .black.opacity(0.18 * openRatio), radius: 16, x: 8)
                .offset(x: sidebarX)
                .gesture(closeGesture)
                .accessibilityHidden(!isSidebarOpen)
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear(perform: openDebugScreen)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .payments(let tab): PaymentsView(initialTab: tab)
                case .todos: TodoListView()
                case .timetable:
                    TimetableView { eventID, day in editTarget = EditTarget(eventID: eventID, day: day) }
                case .search: SearchView(onSelectDay: showDay, initialQuery: DebugLaunch.screen == .search ? "시험" : "")
                case .settings: SettingsView()
                }
            }
            .sheet(isPresented: $showAddSheet) {
                EventEditorSheet(initialDate: selectedDate, calendar: store.calendar) { savedDate in
                    showDay(savedDate)
                }
                .environment(store)
            }
            .sheet(isPresented: $showSounds) {
                NavigationStack { AlarmSoundPicker(selection: $debugSoundID) }
            }
            .sheet(isPresented: $showCategories) {
                CategoryManagerView()
                    .environment(store)
            }
            .sheet(item: $editTarget) { target in
                if let event = store.event(id: target.eventID) {
                    EventEditorSheet(editing: event, on: target.day, calendar: store.calendar) { savedDate in
                        showDay(savedDate)
                    }
                    .environment(store)
                }
            }
        }
        // 지운 직후 아래에 "되돌리기" (다른 화면으로 들어가 있어도 보이도록 NavigationStack 위에)
        .overlay(alignment: .bottom) {
            if let snapshot = store.undoSnapshot {
                UndoToast(message: snapshot.message) {
                    withAnimation { store.undo() }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: snapshot.id) {
                    try? await Task.sleep(for: .seconds(6))
                    withAnimation { store.clearUndo(id: snapshot.id) }
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.undoSnapshot?.id)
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
        case .payments: path = [.payments(.status)]
        case .paymentsManage: path = [.payments(.manage)]
        case .day: isDayOpen = true
        case .todos: path = [.todos]
        case .timetable, .semester: path = [.timetable]
        case .search: path = [.search]
        case .settings: path = [.settings]
        case .categories: showCategories = true
        case .sounds: showSounds = true
        case .holiday:
            // 다음 대체공휴일이 있는 달 (설날·추석 연휴와 대체공휴일을 함께 보기 좋음) + 음력 날짜 보기
            var preferences = store.preferences
            preferences.showLunarDates = true
            store.apply(preferences)
            let calendar = store.calendar
            if let day = (1...400).lazy
                .compactMap({ calendar.date(byAdding: .day, value: $0, to: .now) })
                .first(where: { KoreanHolidays.holidays(on: $0, calendar: calendar).contains(where: \.isSubstitute) }) {
                selectedDate = day
                month = day
                isDayOpen = true
            }
        case .edit:
            isDayOpen = true
            if let eventID = store.items(on: .now).compactMap(\.eventID).first {
                editTarget = EditTarget(eventID: eventID, day: .now)
            }
        case .calendar, nil: break
        }
    }

    /// 다른 화면에서 날짜를 누르면 캘린더로 돌아와 그날을 보여 준다
    private func showDay(_ day: Date) {
        path.removeAll()
        selectedDate = day
        month = day
        isDayOpen = true
    }

    private func edit(_ eventID: UUID, _ day: Date) {
        editTarget = EditTarget(eventID: eventID, day: day)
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

/// 지운 뒤 잠깐 보이는 "되돌리기" 안내
struct UndoToast: View {
    let message: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .foregroundStyle(Color.inkMuted)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("되돌리기", action: onUndo)
                .font(.subheadline.bold())
                .foregroundStyle(Color.brand)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)   // 떠 있는 안내라 카드와 달리 그림자
        .accessibilityElement(children: .contain)
    }
}
