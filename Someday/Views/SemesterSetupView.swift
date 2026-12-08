import SwiftUI

/// 학기 시간표 한 번에 등록
/// - 학기 기간·카테고리·공휴일 건너뛰기를 정하고, 수업마다 이름·장소·요일·시간을 넣으면
///   수업마다 "매주, 학기 끝까지" 반복 일정이 만들어진다 (`SemesterPlan`)
/// - 같은 과목이 요일마다 시간이 다르면 수업을 두 줄로 넣는다
struct SemesterSetupView: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var plan: SemesterPlan
    /// 등록이 끝나면 학기 첫날을 알려 준다 (시간표를 그 주로 옮기려고)
    var onSaved: (Date) -> Void = { _ in }

    init(plan: SemesterPlan, onSaved: @escaping (Date) -> Void = { _ in }) {
        _plan = State(initialValue: plan)
        self.onSaved = onSaved
    }

    private var calendar: Calendar { store.calendar }
    private var summary: (classes: Int, skipped: Int) { plan.summary(calendar: calendar) }

    var body: some View {
        NavigationStack {
            Form {
                termSection
                ForEach($plan.courses) { $course in
                    courseSection($course)
                }
                addCourseSection
            }
            .themedList()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("학기 시간표 등록")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("등록") { save() }
                        .fontWeight(.semibold)
                        .disabled(plan.validCourses.isEmpty || plan.end < plan.start)
                }
            }
        }
    }

    // MARK: - 학기

    private var termSection: some View {
        Section {
            DatePicker("시작", selection: $plan.start, displayedComponents: .date)
            DatePicker("종료", selection: $plan.end, in: plan.start..., displayedComponents: .date)
            Picker("카테고리", selection: $plan.categoryID) {
                ForEach(store.categories) { category in
                    Text(category.name).tag(category.id)
                }
            }
            Toggle("공휴일엔 수업 빼기", isOn: $plan.skipsHolidays)
        } header: {
            Text("학기")
        } footer: {
            Text(summaryText)
        }
    }

    private var summaryText: String {
        let count = plan.validCourses.count
        guard count > 0 else { return "아래에 수업 이름과 요일을 넣으면 학기 동안 매주 반복돼요." }
        var text = "수업 \(count)개 · 학기 동안 총 \(summary.classes)회"
        if plan.skipsHolidays && summary.skipped > 0 {
            text += " (공휴일 \(summary.skipped)회 빠짐)"
        }
        return text + ". 등록한 뒤에는 수업마다 따로 고치거나 지울 수 있어요."
    }

    // MARK: - 수업

    private func courseSection(_ course: Binding<SemesterPlan.Course>) -> some View {
        let index = (plan.courses.firstIndex { $0.id == course.wrappedValue.id } ?? 0) + 1
        return Section {
            TextField("수업 이름 (예: 자료구조)", text: course.title)
            TextField("강의실 (선택)", text: course.location)
            weekdayPicker(course.weekdays)
            DatePicker("시작", selection: timeBinding(course.startMinute), displayedComponents: .hourAndMinute)
            DatePicker("끝", selection: timeBinding(course.endMinute), displayedComponents: .hourAndMinute)
            if course.wrappedValue.endMinute <= course.wrappedValue.startMinute {
                Label("끝나는 시간이 시작보다 늦어야 해요", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Color.warningText)
            }
        } header: {
            HStack {
                Text("수업 \(index)")
                Spacer()
                if plan.courses.count > 1 {
                    Button("빼기", role: .destructive) {
                        withAnimation { plan.courses.removeAll { $0.id == course.wrappedValue.id } }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.destructive)
                    .textCase(nil)
                }
            }
        }
    }

    private var addCourseSection: some View {
        Section {
            Button {
                withAnimation { plan.courses.append(nextCourse()) }
            } label: {
                Label("수업 추가", systemImage: "plus.circle")
            }
        }
    }

    /// 새 수업은 마지막 수업이 끝난 다음 시간부터 같은 길이로
    private func nextCourse() -> SemesterPlan.Course {
        guard let last = plan.courses.last else { return SemesterPlan.Course() }
        let length = max(30, last.endMinute - last.startMinute)
        let start = min(last.endMinute + 15, 22 * 60)
        return SemesterPlan.Course(startMinute: start, endMinute: min(start + length, 23 * 60 + 55))
    }

    /// 요일 여러 개 고르기 (주 시작 요일부터)
    private func weekdayPicker(_ weekdays: Binding<Set<Int>>) -> some View {
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        return HStack(spacing: 6) {
            ForEach(order, id: \.self) { weekday in
                let isOn = weekdays.wrappedValue.contains(weekday)
                Button {
                    if isOn { weekdays.wrappedValue.remove(weekday) } else { weekdays.wrappedValue.insert(weekday) }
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
        .padding(.vertical, 2)
    }

    /// "자정부터 몇 분" ↔ 시간 고르기
    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: {
                calendar.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }

    private func save() {
        guard store.addSemester(plan) > 0 else { return }
        onSaved(plan.start)
        dismiss()
    }
}

extension SemesterPlan {
    /// 화면을 처음 열 때 값: 오늘 기준 학기, "수업" 카테고리(없으면 첫 카테고리)
    static func initial(store: ScheduleStore, today: Date = .now) -> SemesterPlan {
        let term = defaultTerm(today: today, calendar: store.calendar)
        let categoryID = store.categories.first { $0.id == "lecture" }?.id ?? store.categories.first?.id ?? "lecture"
        return SemesterPlan(start: term.start, end: term.end, categoryID: categoryID)
    }

    /// 스크린샷용 예시
    static func sample(store: ScheduleStore) -> SemesterPlan {
        var plan = initial(store: store)
        plan.courses = [
            Course(title: "자료구조", location: "공학관 302", weekdays: [2, 4], startMinute: 10 * 60, endMinute: 11 * 60 + 15),
            Course(title: "선형대수", location: "자연대 105", weekdays: [3, 5], startMinute: 13 * 60, endMinute: 14 * 60 + 15),
        ]
        return plan
    }
}
