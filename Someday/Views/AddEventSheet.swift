import SwiftUI

/// 새 일정 추가
/// - 반복: "그날만" 또는 "매주 ○요일"
/// - 매주 반복은 반드시 종료일까지만 (종료일은 시작일 이후로만 고를 수 있음)
/// - 여러 날 일정: 시작일 ~ 종료일, 달력에 이어진 막대로 표시. 반복은 할 수 없음
struct AddEventSheet: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum RepeatOption: Hashable {
        case once, weekly
    }

    private let calendar: Calendar
    private let onSaved: (Date) -> Void

    @State private var title = ""
    @State private var start: Date
    @State private var category: EventCategory = .lecture
    @State private var repeatOption: RepeatOption = .once
    @State private var until: Date
    @State private var isMultiDay = false
    @State private var endDay: Date

    init(initialDate: Date, calendar: Calendar, onSaved: @escaping (Date) -> Void) {
        let start = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: initialDate) ?? initialDate
        self.calendar = calendar
        self.onSaved = onSaved
        _start = State(initialValue: start)
        _until = State(initialValue: calendar.date(byAdding: .weekOfYear, value: 4, to: start) ?? start)
        _endDay = State(initialValue: calendar.date(byAdding: .day, value: 1, to: start) ?? start)
    }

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
                        .foregroundStyle(Color.accentBlue)
                    }
                }

                Section("카테고리") {
                    HStack(spacing: 6) {
                        ForEach(EventCategory.selectable) { item in
                            let isOn = item == category
                            Button {
                                category = item
                            } label: {
                                HStack(spacing: 5) {
                                    Circle().fill(item.color).frame(width: 7, height: 7)
                                    Text(item.name).font(.footnote.weight(.medium))
                                }
                                .foregroundStyle(isOn ? Color.selectionText : Color.primary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(isOn ? Color.selectionFill : Color(.secondarySystemBackground))
                                )
                            }
                            .buttonStyle(.borderless)
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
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
                            .foregroundStyle(Color.adaptive(light: 0x1B3A8A, dark: 0x9DB6FF))
                        }
                    } header: {
                        Text("반복")
                    } footer: {
                        if repeatOption == .weekly {
                            Text("매주 반복은 종료일까지만 설정할 수 있어요.")
                        }
                    }
                }
            }
            .navigationTitle("새 일정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                        .disabled(!canSave)
                }
            }
            .onChange(of: start) { _, newStart in
                // 시작일을 종료일 뒤로 옮기면 종료일도 따라감
                if until < newStart { until = newStart }
                if endDay < earliestEndDay { endDay = earliestEndDay }
            }
        }
    }

    private func save() {
        // 여러 날 일정은 반복하지 않는다
        let rule: RepeatRule = !isMultiDay && repeatOption == .weekly ? .weekly(until: until) : .once
        store.add(ScheduleEvent(
            title: title.trimmingCharacters(in: .whitespaces),
            start: start,
            category: category,
            repeatRule: rule,
            endDay: isMultiDay ? endDay : nil
        ))
        onSaved(start)
        dismiss()
    }
}

#Preview("새 일정") {
    AddEventSheet(initialDate: .now, calendar: .korean) { _ in }
        .environment(ScheduleStore())
}
