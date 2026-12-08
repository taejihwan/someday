import SwiftUI

/// 새 일정 추가 / 일정 수정
/// - 날짜와 시간: 하루 종일, 여러 날, 끝나는 시간
/// - 반복: 안 함 / 매일 / 매주(요일 여러 개) / 매월 / 매년(음력 가능), N일·주·개월·년마다, 종료일
///   (매일·매주는 종료일이 꼭 있어야 하고, 매월·매년은 없어도 된다)
/// - 수정할 때 반복 일정이면 저장·삭제 전에 "이 일정만 / 이후 일정 모두"를 고른다
/// - 여러 날 일정은 반복할 수 없다
/// - 섹션을 나눠 둔 것은 Xcode 26 컴파일러가 한 덩어리 body를 시간 안에 검사하지 못해서
struct EventEditorSheet: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum PendingAction {
        case save, delete
    }

    private let calendar: Calendar
    private let onSaved: (Date) -> Void
    /// 수정 중인 일정과 누른 날짜 (nil이면 새 일정)
    private let editing: (event: ScheduleEvent, day: Date)?

    @State private var title = ""
    @State private var start: Date
    @State private var isAllDay = false
    @State private var isMultiDay = false
    @State private var endDay: Date
    @State private var hasEndTime = false
    @State private var endTime: Date
    /// nil이면 첫 번째 카테고리
    @State private var categoryID: String?
    @State private var showNewCategory = false
    /// nil이면 반복 안 함
    @State private var frequency: RepeatFrequency?
    @State private var interval = 1
    @State private var weekdays: Set<Int> = []
    @State private var hasUntil = true
    @State private var until: Date
    @State private var lunar = false
    /// 알람: nil이면 끔, 아니면 시작 몇 분 전
    @State private var alarmMinutes: Int?
    @State private var alarmSoundID = AlarmSoundLibrary.defaultID
    @State private var memo = ""
    @State private var location = ""
    @State private var pinnedDDay = false
    @State private var quickText = ""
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
        _endTime = State(initialValue: calendar.date(byAdding: .hour, value: 1, to: start) ?? start)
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
        _isAllDay = State(initialValue: event.isAllDay)
        let isMultiDay = event.isMultiDay(calendar: calendar)
        _isMultiDay = State(initialValue: isMultiDay)
        _endDay = State(initialValue: isMultiDay ? (event.endDay ?? start) : (calendar.date(byAdding: .day, value: 1, to: start) ?? start))
        _hasEndTime = State(initialValue: event.endTime != nil)
        _endTime = State(initialValue: event.endTime ?? calendar.date(byAdding: .hour, value: 1, to: start) ?? start)

        let recurrence = event.isRepeating ? event.repeatRule.recurrence : nil
        _frequency = State(initialValue: recurrence?.frequency)
        _interval = State(initialValue: recurrence?.interval ?? 1)
        _weekdays = State(initialValue: recurrence?.weekdays ?? [])
        _hasUntil = State(initialValue: recurrence == nil || recurrence?.until != nil)
        _until = State(initialValue: recurrence?.until ?? calendar.date(byAdding: .weekOfYear, value: 4, to: start) ?? start)
        _lunar = State(initialValue: recurrence?.lunar ?? false)

        _alarmMinutes = State(initialValue: event.alarm?.minutesBefore)
        _alarmSoundID = State(initialValue: event.alarm?.soundID ?? AlarmSoundLibrary.defaultID)
        _memo = State(initialValue: event.memo)
        _location = State(initialValue: event.location)
        _pinnedDDay = State(initialValue: event.pinnedDDay)
    }

    private var isEditing: Bool { editing != nil }
    private var isEditingRepeat: Bool { editing?.event.isRepeating ?? false }

    /// 고른 카테고리 (지워졌으면 첫 번째)
    private var selectedCategoryID: String {
        if let categoryID, store.categories.contains(where: { $0.id == categoryID }) { return categoryID }
        return store.categories.first?.id ?? EventCategory.defaults[0].id
    }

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
            withDialogs(form)
        }
    }

    private var form: some View {
        Form {
            if !isEditing { quickSection }
            titleSection
            dateSection
            categorySection
            if !isMultiDay { repeatSection }
            alarmSection
            detailSection
            if isEditing { deleteSection }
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
    }

    // MARK: - 한 줄 입력

    private var quickSection: some View {
        Section {
            HStack {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.brand)
                    .accessibilityHidden(true)
                TextField("한 줄로 입력: 내일 오후 3시 팀플", text: $quickText)
                    .submitLabel(.done)
                    .onSubmit(applyQuickText)
            }
        } footer: {
            Text("날짜·시간·반복을 알아서 채워요. 예: \"금요일 저녁 7시 동아리\", \"매주 월수 9시 수업\", \"12월 25일 종일 여행\"")
        }
    }

    private func applyQuickText() {
        guard let parsed = QuickInputParser.parse(quickText, now: .now, calendar: calendar) else { return }
        withAnimation {
            title = parsed.title
            start = parsed.start
            isAllDay = parsed.isAllDay
            if let endTime = parsed.endTime {
                hasEndTime = true
                self.endTime = endTime
            }
            if let recurrence = parsed.recurrence {
                frequency = recurrence.frequency
                interval = recurrence.interval
                weekdays = recurrence.weekdays
                hasUntil = recurrence.until != nil || !recurrence.allowsNoEnd
                if let recurrenceUntil = recurrence.until { until = recurrenceUntil }
            }
        }
        quickText = ""
    }

    // MARK: - 제목

    private var titleSection: some View {
        Section("제목") {
            TextField("일정 이름", text: $title)
        }
    }

    // MARK: - 날짜와 시간

    private var dateSection: some View {
        Section("날짜와 시간") {
            Toggle("하루 종일", isOn: $isAllDay.animation())
            Toggle("여러 날 일정", isOn: $isMultiDay.animation())
            DatePicker(isMultiDay ? "시작일" : "날짜", selection: $start, displayedComponents: .date)
            if isMultiDay {
                DatePicker("종료일", selection: $endDay, in: earliestEndDay..., displayedComponents: .date)
            }
            if !isAllDay {
                DatePicker(isMultiDay ? "시작 시간" : "시간", selection: $start, displayedComponents: .hourAndMinute)
                Toggle("끝나는 시간", isOn: $hasEndTime.animation())
                if hasEndTime {
                    DatePicker(isMultiDay ? "마지막 날 끝 시간" : "끝 시간", selection: $endTime, displayedComponents: .hourAndMinute)
                }
            }
            if isMultiDay {
                Label(
                    "\(DateText.monthDay.string(from: start))부터 \(DateText.monthDay.string(from: endDay))까지 \(dayCount)일, 달력에 이어서 보여요.",
                    systemImage: "arrow.left.and.right"
                )
                .font(.footnote)
                .foregroundStyle(Color.brand)
            }
        }
        .onChange(of: start) { _, newStart in
            // 시작일을 종료일 뒤로 옮기면 종료일도 따라감
            if until < newStart { until = newStart }
            if endDay < earliestEndDay { endDay = earliestEndDay }
            if !isMultiDay && hasEndTime && minutes(of: endTime) <= minutes(of: newStart) {
                endTime = calendar.date(byAdding: .hour, value: 1, to: newStart) ?? newStart
            }
        }
    }

    private func minutes(of date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    // MARK: - 카테고리

    private var categorySection: some View {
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
    }

    // MARK: - 반복

    private var repeatSection: some View {
        Section {
            Picker("반복", selection: $frequency.animation()) {
                Text("안 함").tag(RepeatFrequency?.none)
                ForEach(RepeatFrequency.allCases) { item in
                    Text(item.name).tag(RepeatFrequency?.some(item))
                }
            }
            if let frequency {
                Stepper(value: $interval, in: 1...30) {
                    Text(interval == 1 ? frequency.name : "\(interval)\(frequency.unit)마다")
                }
                if frequency == .weekly { weekdayPicker }
                if frequency == .yearly {
                    Toggle("음력으로 (음력 생일 등)", isOn: $lunar)
                }
                if frequency.isEndOptional {
                    Toggle("종료일", isOn: $hasUntil.animation())
                }
                if hasUntil || !frequency.isEndOptional {
                    DatePicker("종료일", selection: $until, in: calendar.startOfDay(for: start)..., displayedComponents: .date)
                }
                if let summary = repeatSummary {
                    Label(summary, systemImage: "repeat")
                        .font(.footnote)
                        .foregroundStyle(Color.brand)
                }
            }
        } header: {
            Text("반복")
        } footer: {
            if let frequency, !frequency.isEndOptional {
                Text("매일·매주 반복은 종료일까지만 설정할 수 있어요. 그 달에 없는 날짜(31일, 2월 29일 등)는 건너뛰어요.")
            } else if frequency != nil {
                Text("그 달에 없는 날짜(31일, 2월 29일, 음력 30일 등)는 건너뛰어요.")
            }
        }
        .onChange(of: frequency) { _, newValue in
            // 매주로 바꾸면 시작일의 요일을 골라 둔다
            if newValue == .weekly && weekdays.isEmpty {
                weekdays = [calendar.component(.weekday, from: start)]
            }
            if newValue == .daily || newValue == .weekly { hasUntil = true }
        }
    }

    /// 요일 여러 개 고르기 (주 시작 요일부터)
    private var weekdayPicker: some View {
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        return HStack(spacing: 6) {
            ForEach(order, id: \.self) { weekday in
                let isOn = weekdays.contains(weekday)
                Button {
                    if isOn {
                        if weekdays.count > 1 { weekdays.remove(weekday) }   // 하나는 남긴다
                    } else {
                        weekdays.insert(weekday)
                    }
                } label: {
                    Text(Recurrence.weekdayNames[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOn ? Color.selectionText : Color.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Circle().fill(isOn ? Color.selectionFill : Color.surfaceMuted))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("\(Recurrence.weekdayNames[weekday - 1])요일")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private var recurrence: Recurrence? {
        guard let frequency, !isMultiDay else { return nil }
        let keepsUntil = hasUntil || !frequency.isEndOptional
        return Recurrence(
            frequency: frequency,
            interval: interval,
            weekdays: frequency == .weekly ? weekdays : [],
            until: keepsUntil ? until : nil,
            lunar: frequency == .yearly && lunar
        )
    }

    /// "매주 월·수 · 총 8번" 같은 설명
    private var repeatSummary: String? {
        guard let recurrence else { return nil }
        let preview = ScheduleEvent(title: "", start: start, categoryID: "", repeatRule: .repeating(recurrence))
        let text = recurrence.describe(start: start, calendar: calendar)
        guard let until = recurrence.until else { return text + ", 계속 반복돼요." }
        return "\(text), \(DateText.monthDay.string(from: until))까지 총 \(preview.occurrenceCount(calendar: calendar))번 반복돼요."
    }

    // MARK: - 알람

    private var alarmSection: some View {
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
            } else if isAllDay {
                Text("하루 종일 일정은 그날 오전 9시를 기준으로 알려요.")
            }
        }
    }

    // MARK: - 장소·메모·D-day

    private var detailSection: some View {
        Section("더 보기") {
            TextField("장소", text: $location)
            TextField("메모", text: $memo, axis: .vertical)
                .lineLimit(2...6)
            Toggle("사이드바에 D-day 고정", isOn: $pinnedDDay)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("일정 삭제", role: .destructive) {
                pendingAction = .delete
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 대화상자

    private func withDialogs<Content: View>(_ content: Content) -> some View {
        content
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

    // MARK: - 저장

    private func save(scope: EditScope) {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        let savedStart = isAllDay ? calendar.startOfDay(for: start) : start
        // 하루 일정인데 끝 시각이 시작보다 빠르면 끝 시각은 넣지 않는다
        let validEnd = hasEndTime && !isAllDay && (isMultiDay || minutes(of: endTime) > minutes(of: start))

        var event = editing?.event ?? ScheduleEvent(title: trimmed, start: savedStart, categoryID: selectedCategoryID)
        event.title = trimmed
        event.start = savedStart
        event.categoryID = selectedCategoryID
        event.repeatRule = recurrence.map { .repeating($0) } ?? .once
        event.endDay = isMultiDay ? endDay : nil
        event.isAllDay = isAllDay
        event.endTime = validEnd ? endTime : nil
        event.alarm = alarmMinutes.map { EventAlarm(minutesBefore: $0, soundID: alarmSoundID) }
        event.memo = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        event.location = location.trimmingCharacters(in: .whitespaces)
        event.pinnedDDay = pinnedDDay

        if let editing {
            store.update(event, on: editing.day, scope: scope)   // 같은 id를 유지
        } else {
            store.add(event)
        }
        onSaved(savedStart)
        dismiss()
    }

    private func delete(scope: EditScope) {
        guard let editing else { return }
        store.delete(eventID: editing.event.id, on: editing.day, scope: scope)
        dismiss()
    }
}

private extension RepeatFrequency {
    /// 종료일 없이 계속 반복해도 되는지 (생일 같은 매년·매월)
    var isEndOptional: Bool { self == .monthly || self == .yearly }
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
