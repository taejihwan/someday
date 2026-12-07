import SwiftUI

/// 새 일정 추가 / 일정 수정
/// - 수정할 때 반복 일정이면 저장·삭제 전에 "이 일정만 / 이후 일정 모두"를 고른다
/// - 반복: "그날만" 또는 "매주 ○요일"
/// - 매주 반복은 반드시 종료일까지만 (종료일은 시작일 이후로만 고를 수 있음)
/// - 여러 날 일정: 시작일 ~ 종료일, 달력에 이어진 막대로 표시. 반복은 할 수 없음
struct EventEditorSheet: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum RepeatOption: Hashable {
        case once, weekly
    }

    private enum PendingAction {
        case save, delete
    }

    private let calendar: Calendar
    private let onSaved: (Date) -> Void
    /// 수정 중인 일정과 누른 날짜 (nil이면 새 일정)
    private let editing: (event: ScheduleEvent, day: Date)?

    @State private var title = ""
    @State private var start: Date
    /// nil이면 첫 번째 카테고리
    @State private var categoryID: String?
    @State private var showNewCategory = false
    @State private var repeatOption: RepeatOption = .once
    @State private var until: Date
    @State private var isMultiDay = false
    @State private var endDay: Date
    /// 알람: nil이면 끔, 아니면 시작 몇 분 전
    @State private var alarmMinutes: Int?
    @State private var alarmSoundID = AlarmSoundLibrary.defaultID
    @State private var pendingAction: PendingAction?

    /// 새 일정
    init(initialDate: Date, calendar: Calendar, onSaved: @escaping (Date) -> Void) {
        let start = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: initialDate) ?? initialDate
        self.calendar = calendar
        self.onSaved = onSaved
        self.editing = nil
        _start = State(initialValue: start)
        _until = State(initialValue: calendar.date(byAdding: .weekOfYear, value: 4, to: start) ?? start)
        _endDay = State(initialValue: calendar.date(byAdding: .day, value: 1, to: start) ?? start)
    }

    /// 일정 수정. `day`는 달력에서 누른 날 (반복 일정이면 그 회차)
    init(editing event: ScheduleEvent, on day: Date, calendar: Calendar, onSaved: @escaping (Date) -> Void) {
        self.calendar = calendar
        self.onSaved = onSaved
        self.editing = (event, day)

        // 반복 일정은 누른 회차 날짜로, 나머지는 원래 시작일로 채운다
        let time = calendar.dateComponents([.hour, .minute], from: event.start)
        let start = event.isRepeating
            ? calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: day) ?? event.start
            : event.start

        _title = State(initialValue: event.title)
        _categoryID = State(initialValue: event.categoryID)
        _start = State(initialValue: start)
        if event.isRepeating, case .weekly(let until) = event.repeatRule {
            _repeatOption = State(initialValue: .weekly)
            _until = State(initialValue: until)
        } else {
            _until = State(initialValue: calendar.date(byAdding: .weekOfYear, value: 4, to: start) ?? start)
        }
        let isMultiDay = event.isMultiDay(calendar: calendar)
        _isMultiDay = State(initialValue: isMultiDay)
        _endDay = State(initialValue: isMultiDay ? (event.endDay ?? start) : (calendar.date(byAdding: .day, value: 1, to: start) ?? start))
        _alarmMinutes = State(initialValue: event.alarm?.minutesBefore)
        _alarmSoundID = State(initialValue: event.alarm?.soundID ?? AlarmSoundLibrary.defaultID)
    }

    private var isEditing: Bool { editing != nil }

    /// 고른 카테고리 (지워졌으면 첫 번째)
    private var selectedCategoryID: String {
        if let categoryID, store.categories.contains(where: { $0.id == categoryID }) { return categoryID }
        return store.categories.first?.id ?? EventCategory.defaults[0].id
    }
    private var isEditingRepeat: Bool { editing?.event.isRepeating ?? false }

    private var weekdayText: String { DateText.weekday.string(from: start) }

    private var repeatCount: Int { calendar.daysBetween(start, until) / 7 + 1 }

    private var dayCount: Int { calendar.daysBetween(start, endDay) + 1 }

    /// 여러 날 일정의 종료일은 시작일 다음 날부터
    private var earliestEndDay: Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start)) ?? start
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("제목") {
                    TextField("일정 이름", text: $title)
                }

                Section("날짜와 시간") {
                    Toggle("여러 날 일정", isOn: $isMultiDay.animation())
                    DatePicker(isMultiDay ? "시작일" : "날짜", selection: $start, displayedComponents: .date)
                    if isMultiDay {
                        DatePicker("종료일", selection: $endDay, in: earliestEndDay..., displayedComponents: .date)
                    }
                    DatePicker(isMultiDay ? "시작 시간" : "시간", selection: $start, displayedComponents: .hourAndMinute)

                    if isMultiDay {
                        Label(
                            "\(DateText.monthDay.string(from: start))부터 \(DateText.monthDay.string(from: endDay))까지 \(dayCount)일, 달력에 이어서 보여요.",
                            systemImage: "arrow.left.and.right"
                        )
                        .font(.footnote)
                        .foregroundStyle(Color.brand)
                    }
                }

                Section("카테고리") {
                    // 카테고리가 많아지면 옆으로 넘겨 본다
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(store.categories) { item in
                                let isOn = item.id == selectedCategoryID
                                Button {
                                    categoryID = item.id
                                } label: {
                                    CategoryChip(category: item, isOn: isOn)
                                }
                                .buttonStyle(.borderless)
                                .accessibilityAddTraits(isOn ? .isSelected : [])
                            }

                            Button {
                                showNewCategory = true
                            } label: {
                                Label("새 카테고리", systemImage: "plus")
                                    .font(.footnote.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .strokeBorder(Color(.systemGray3), style: StrokeStyle(lineWidth: 1, dash: [4]))
                                    )
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                if !isMultiDay {
                    Section {
                        Picker("반복", selection: $repeatOption) {
                            Text("그날만").tag(RepeatOption.once)
                            Text("매주 \(weekdayText)요일").tag(RepeatOption.weekly)
                        }
                        .pickerStyle(.segmented)

                        if repeatOption == .weekly {
                            DatePicker(
                                "반복 종료일",
                                selection: $until,
                                in: calendar.startOfDay(for: start)...,
                                displayedComponents: .date
                            )

                            Label(
                                "\(DateText.monthDay.string(from: start))부터 \(DateText.monthDay.string(from: until))까지 매주 \(weekdayText)요일, 총 \(repeatCount)번 반복돼요.",
                                systemImage: "repeat"
                            )
                            .font(.footnote)
                            .foregroundStyle(Color.brand)
                        }
                    } header: {
                        Text("반복")
                    } footer: {
                        if repeatOption == .weekly {
                            Text("매주 반복은 종료일까지만 설정할 수 있어요.")
                        }
                    }
                }

                Section {
                    Picker("알람", selection: $alarmMinutes) {
                        Text("없음").tag(Int?.none)
                        ForEach(EventAlarm.offsetChoices, id: \.self) { minutes in
                            Text(EventAlarm.offsetText(minutes)).tag(Int?.some(minutes))
                        }
                    }
                    if alarmMinutes != nil {
                        NavigationLink {
                            AlarmSoundPicker(selection: $alarmSoundID)
                        } label: {
                            LabeledContent("소리", value: AlarmSoundLibrary.sound(id: alarmSoundID).name)
                        }
                    }
                } header: {
                    Text("알람")
                } footer: {
                    if alarmMinutes != nil {
                        Text(AlarmSupport.hasSystemAlarms
                             ? "시계 앱 알람처럼 무음 모드에서도 울려요. 처음 한 번 알람 허용을 물어봐요."
                             : "알림 소리로 울려요. 무음 모드에서는 진동만 울릴 수 있어요 (iOS 26부터는 무음에서도 울림).")
                    }
                }

                if isEditing {
                    Section {
                        Button("일정 삭제", role: .destructive) {
                            pendingAction = .delete
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .themedList()
            .navigationTitle(isEditing ? "일정 수정" : "새 일정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        // 반복 일정을 고치면 어디까지 바꿀지 먼저 묻는다
                        if isEditingRepeat { pendingAction = .save } else { save(scope: .thisAndFollowing) }
                    }
                    .disabled(!canSave)
                }
            }
            .sheet(isPresented: $showNewCategory) {
                CategoryEditorSheet(editing: nil) { created in
                    categoryID = created.id   // 만든 카테고리를 바로 고름
                }
                .environment(store)
            }
            .confirmationDialog(
                dialogTitle,
                isPresented: Binding(get: { pendingAction != nil }, set: { if !$0 { pendingAction = nil } }),
                titleVisibility: .visible,
                presenting: pendingAction
            ) { action in
                if isEditingRepeat {
                    Button(action == .delete ? "이 일정만 삭제" : "이 일정만 변경", role: action == .delete ? .destructive : nil) {
                        perform(action, scope: .thisOnly)
                    }
                    Button(action == .delete ? "이후 일정 모두 삭제" : "이후 일정 모두 변경", role: action == .delete ? .destructive : nil) {
                        perform(action, scope: .thisAndFollowing)
                    }
                } else {
                    Button("삭제", role: .destructive) { perform(action, scope: .thisAndFollowing) }
                }
                Button("취소", role: .cancel) {}
            }
            .onChange(of: start) { _, newStart in
                // 시작일을 종료일 뒤로 옮기면 종료일도 따라감
                if until < newStart { until = newStart }
                if endDay < earliestEndDay { endDay = earliestEndDay }
            }
        }
    }

    private var dialogTitle: String {
        switch pendingAction {
        case .delete: isEditingRepeat ? "반복 일정을 삭제할까요?" : "이 일정을 삭제할까요?"
        default: "반복 일정을 어떻게 바꿀까요?"
        }
    }

    private func perform(_ action: PendingAction, scope: EditScope) {
        switch action {
        case .save: save(scope: scope)
        case .delete: delete(scope: scope)
        }
    }

    private func save(scope: EditScope) {
        // 여러 날 일정은 반복하지 않는다
        let rule: RepeatRule = !isMultiDay && repeatOption == .weekly ? .weekly(until: until) : .once
        let trimmed = title.trimmingCharacters(in: .whitespaces)

        if let editing {
            var edited = editing.event   // 같은 id를 유지
            edited.title = trimmed
            edited.start = start
            edited.categoryID = selectedCategoryID
            edited.repeatRule = rule
            edited.endDay = isMultiDay ? endDay : nil
            edited.alarm = alarm
            store.update(edited, on: editing.day, scope: scope)
        } else {
            store.add(ScheduleEvent(
                title: trimmed,
                start: start,
                categoryID: selectedCategoryID,
                repeatRule: rule,
                endDay: isMultiDay ? endDay : nil,
                alarm: alarm
            ))
        }
        onSaved(start)
        dismiss()
    }

    private var alarm: EventAlarm? {
        alarmMinutes.map { EventAlarm(minutesBefore: $0, soundID: alarmSoundID) }
    }

    private func delete(scope: EditScope) {
        guard let editing else { return }
        store.delete(eventID: editing.event.id, on: editing.day, scope: scope)
        dismiss()
    }
}

#Preview("새 일정") {
    EventEditorSheet(initialDate: .now, calendar: .korean) { _ in }
        .environment(ScheduleStore())
}

#Preview("일정 수정") {
    let store = ScheduleStore()
    return EventEditorSheet(editing: store.events[0], on: .now, calendar: store.calendar) { _ in }
        .environment(store)
}
