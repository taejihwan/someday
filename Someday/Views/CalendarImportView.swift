import SwiftUI
import EventKit

/// iPhone 기본 캘린더에서 일정 가져오기
/// 1. 캘린더 접근 허용 → 2. 가져올 캘린더·기간·카테고리 고르기 → 3. 가져오기
struct CalendarImportView: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var importer = CalendarImporter()
    @State private var access: CalendarImporter.Access = .notDetermined
    @State private var calendars: [EKCalendar] = []
    @State private var selectedIDs: Set<String> = []
    @State private var startDate = Calendar.korean.date(byAdding: .month, value: -1, to: .now) ?? .now
    @State private var endDate = Calendar.korean.date(byAdding: .month, value: 6, to: .now) ?? .now
    @State private var categoryID: String?
    @State private var preview: [ScheduleEvent] = []
    @State private var resultMessage: String?

    private var calendar: Calendar { store.calendar }
    private var selectedCategoryID: String { categoryID ?? store.categories.first?.id ?? "personal" }

    var body: some View {
        List {
            switch access {
            case .notDetermined:
                Section {
                    Button("캘린더 접근 허용하기") {
                        Task {
                            _ = await importer.requestAccess()
                            refresh()
                        }
                    }
                } footer: {
                    Text("기본 캘린더 앱의 일정을 읽어서 Someday로 복사해요. 기본 캘린더는 바뀌지 않아요.")
                }
            case .denied:
                Section {
                    Text("캘린더 접근이 꺼져 있어요. 설정 앱 → Someday → 캘린더에서 '전체 접근'을 켜 주세요.")
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("설정 열기", destination: url)
                    }
                }
            case .granted:
                Section("가져올 캘린더") {
                    ForEach(calendars, id: \.calendarIdentifier) { item in
                        let isOn = selectedIDs.contains(item.calendarIdentifier)
                        Button {
                            if isOn { selectedIDs.remove(item.calendarIdentifier) } else { selectedIDs.insert(item.calendarIdentifier) }
                            updatePreview()
                        } label: {
                            HStack {
                                Circle().fill(Color(cgColor: item.cgColor)).frame(width: 10, height: 10)
                                Text(item.title)
                                Spacer()
                                if isOn { Image(systemName: "checkmark").foregroundStyle(Color.brand) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("기간") {
                    DatePicker("시작", selection: $startDate, displayedComponents: .date)
                    DatePicker("끝", selection: $endDate, in: startDate..., displayedComponents: .date)
                }

                Section("넣을 카테고리") {
                    Picker("카테고리", selection: Binding(get: { selectedCategoryID }, set: { categoryID = $0 })) {
                        ForEach(store.categories) { category in
                            Text(category.name).tag(category.id)
                        }
                    }
                }

                Section {
                    Button {
                        importEvents()
                    } label: {
                        Label("\(preview.count)개 가져오기", systemImage: "square.and.arrow.down")
                    }
                    .disabled(preview.isEmpty)
                } footer: {
                    Text("반복 일정은 회차마다 하나씩 가져와요. 이미 가져온 일정은 빼고 셌어요.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle("캘린더 가져오기")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refresh)
        .onChange(of: startDate) { updatePreview() }
        .onChange(of: endDate) { updatePreview() }
        .onChange(of: categoryID) { updatePreview() }
        .alert(resultMessage ?? "", isPresented: Binding(get: { resultMessage != nil }, set: { if !$0 { resultMessage = nil } })) {
            Button("확인", role: .cancel) {}
        }
    }

    private func refresh() {
        access = importer.access
        guard access == .granted else { return }
        calendars = importer.calendars()
        if selectedIDs.isEmpty { selectedIDs = Set(calendars.map(\.calendarIdentifier)) }
        updatePreview()
    }

    private func updatePreview() {
        guard access == .granted else { return }
        let existing = Set(store.events.compactMap(\.externalID))
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: endDate)) ?? endDate
        preview = importer.events(from: calendar.startOfDay(for: startDate), to: end, calendarIDs: selectedIDs,
                                  categoryID: selectedCategoryID, existingIDs: existing, calendar: calendar)
    }

    private func importEvents() {
        let count = preview.count
        for event in preview { store.add(event) }
        preview = []
        resultMessage = "일정 \(count)개를 가져왔어요."
        updatePreview()
    }
}
