import SwiftUI

/// 할 일 체크리스트
/// - 위 입력칸에서 바로 추가 (마감일은 선택)
/// - 동그라미를 눌러 완료, 눌러서 수정, 왼쪽으로 밀어 삭제
/// - 묶음: 마감 지남 / 오늘 / 예정 / 마감일 없음 / 완료
struct TodoListView: View {
    @Environment(ScheduleStore.self) private var store

    @State private var newTitle = ""
    @State private var hasDueDate = false
    @State private var newDueDate = Date.now
    @State private var editing: TodoItem?
    @FocusState private var isInputFocused: Bool

    private let today = Date.now
    private var calendar: Calendar { store.calendar }

    private var open: [TodoItem] { store.todos.filter { !$0.isDone } }

    private var overdue: [TodoItem] { store.overdueTodos(today: today) }
    private var dueToday: [TodoItem] {
        open.filter { $0.dueDate.map { calendar.isDate($0, inSameDayAs: today) } ?? false }
    }
    private var upcoming: [TodoItem] {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) ?? today
        return open
            .filter { $0.dueDate.map { $0 >= tomorrow } ?? false }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }
    private var someday: [TodoItem] { open.filter { $0.dueDate == nil } }
    private var done: [TodoItem] {
        store.todos.filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("할 일 추가", text: $newTitle)
                        .focused($isInputFocused)
                        .submitLabel(.done)
                        .onSubmit(add)
                    Button(action: add) {
                        Image(systemName: "plus.circle.fill").font(.title2)
                    }
                    .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityLabel("추가")
                }
                Toggle("마감일", isOn: $hasDueDate.animation())
                if hasDueDate {
                    DatePicker("날짜", selection: $newDueDate, displayedComponents: .date)
                }
            }

            group("마감 지남", overdue, showsDate: true, tint: .holidayText)
            group("오늘", dueToday, showsDate: false)
            group("예정", upcoming, showsDate: true)
            group("마감일 없음", someday, showsDate: false)

            if !done.isEmpty {
                Section {
                    ForEach(done) { row($0, showsDate: true) }
                } header: {
                    HStack {
                        Text("완료 \(done.count)")
                        Spacer()
                        Button("완료 항목 지우기") { withAnimation { store.clearDoneTodos() } }
                            .font(.caption)
                    }
                }
            }

            if store.todos.isEmpty {
                Text("할 일이 없어요. 위에 입력해서 추가해 보세요.")
                    .foregroundStyle(.secondary)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle("할 일")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { todo in
            TodoEditorSheet(todo: todo).environment(store)
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ items: [TodoItem], showsDate: Bool, tint: Color? = nil) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { row($0, showsDate: showsDate) }
            } header: {
                Text("\(title) \(items.count)").foregroundStyle(tint ?? .secondary)
            }
        }
    }

    private func row(_ todo: TodoItem, showsDate: Bool) -> some View {
        TodoRow(todo: todo, showsDate: showsDate, calendar: calendar) {
            withAnimation { store.toggleTodo(id: todo.id) }
        }
        .contentShape(Rectangle())
        .onTapGesture { editing = todo }
        .swipeActions(edge: .trailing) {
            Button("삭제", role: .destructive) { withAnimation { store.deleteTodo(id: todo.id) } }
        }
    }

    private func add() {
        let title = newTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        withAnimation {
            store.addTodo(TodoItem(title: title, dueDate: hasDueDate ? calendar.startOfDay(for: newDueDate) : nil))
        }
        newTitle = ""
        isInputFocused = true   // 연달아 입력하기 좋게
    }
}

/// 할 일 한 줄 (체크 동그라미 + 제목 + 마감일)
struct TodoRow: View {
    let todo: TodoItem
    var showsDate: Bool
    let calendar: Calendar
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(todo.isDone ? Color.brand : Color.secondary)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(todo.isDone ? "완료 취소" : "완료")
            .sensoryFeedback(.success, trigger: todo.isDone)

            VStack(alignment: .leading, spacing: 2) {
                Text(todo.title)
                    .strikethrough(todo.isDone)
                    .foregroundStyle(todo.isDone ? .secondary : .primary)
                if showsDate, let due = todo.dueDate {
                    Text(DateText.short.string(from: due) + " 마감")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: todo.isDone ? "완료 취소" : "완료", onToggle)
    }
}

/// 할 일 수정 (제목, 마감일, 삭제)
struct TodoEditorSheet: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let todo: TodoItem
    @State private var title: String
    @State private var hasDueDate: Bool
    @State private var dueDate: Date

    init(todo: TodoItem) {
        self.todo = todo
        _title = State(initialValue: todo.title)
        _hasDueDate = State(initialValue: todo.dueDate != nil)
        _dueDate = State(initialValue: todo.dueDate ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("할 일", text: $title)
                Toggle("마감일", isOn: $hasDueDate.animation())
                if hasDueDate {
                    DatePicker("날짜", selection: $dueDate, displayedComponents: .date)
                }
                Section {
                    Button("삭제", role: .destructive) {
                        store.deleteTodo(id: todo.id)
                        dismiss()
                    }
                }
            }
            .themedList()
            .navigationTitle("할 일 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        var edited = todo
                        edited.title = title.trimmingCharacters(in: .whitespaces)
                        edited.dueDate = hasDueDate ? store.calendar.startOfDay(for: dueDate) : nil
                        store.updateTodo(edited)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    NavigationStack {
        TodoListView()
    }
    .environment(ScheduleStore())
}
