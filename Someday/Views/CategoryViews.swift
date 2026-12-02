import SwiftUI

// MARK: - 카테고리 칩

/// 새 일정 화면에서 고르는 카테고리 버튼 모양
struct CategoryChip: View {
    let category: EventCategory
    let isOn: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(category.mark).frame(width: 7, height: 7)
            Text(category.name).font(.footnote.weight(.medium)).lineLimit(1)
        }
        .foregroundStyle(isOn ? Color.selectionText : Color.primary)
        .padding(.horizontal, 12)
        .frame(minWidth: 56, minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isOn ? Color.selectionFill : Color.surfaceMuted)
        )
    }
}

// MARK: - 카테고리 관리

/// 사이드바 "편집"에서 여는 카테고리 목록: 추가, 눌러서 수정, 밀어서 삭제
struct CategoryManagerView: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var editing: EventCategory?
    @State private var showNew = false
    @State private var pendingDelete: EventCategory?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.categories) { category in
                        row(category, count: store.eventCount(categoryID: category.id))
                            .onTapGesture { editing = category }
                            .accessibilityAddTraits(.isButton)
                        .swipeActions(edge: .trailing) {
                            if store.categories.count > 1 {
                                Button("삭제", role: .destructive) { requestDelete(category) }
                            }
                        }
                    }
                    .onMove { from, to in store.categories.move(fromOffsets: from, toOffset: to) }

                    Button {
                        showNew = true
                    } label: {
                        Label("새 카테고리", systemImage: "plus.circle.fill")
                    }
                } footer: {
                    Text("눌러서 이름과 색을 바꾸고, 눈 모양을 눌러 달력에서 숨기거나 보이게 하고, 왼쪽으로 밀어서 지워요. 지운 카테고리의 일정은 맨 위 카테고리로 옮겨져요.")
                }

                Section {
                    row(.payment, count: store.payments.count)
                } footer: {
                    Text("결제는 결제일 화면의 관리 탭에서 관리해요.")
                }
            }
            .themedList()
            .navigationTitle("카테고리")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    EditButton()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
            .sheet(item: $editing) { category in
                CategoryEditorSheet(editing: category) { _ in }
                    .environment(store)
            }
            .sheet(isPresented: $showNew) {
                CategoryEditorSheet(editing: nil) { _ in }
                    .environment(store)
            }
            .confirmationDialog(
                "카테고리를 삭제할까요?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { category in
                Button("삭제", role: .destructive) {
                    withAnimation { store.deleteCategory(id: category.id) }
                }
                Button("취소", role: .cancel) {}
            } message: { category in
                Text("'\(category.name)' 일정 \(store.eventCount(categoryID: category.id))개는 '\(fallbackName(for: category))'(으)로 옮겨져요.")
            }
        }
    }

    private func row(_ category: EventCategory, count: Int) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6)
                .fill(category.fill)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(category.mark, lineWidth: 1.5))
                .frame(width: 20, height: 20)
            Text(category.name)
            Spacer()
            Text("\(count)개")
                .font(.footnote)
                .foregroundStyle(.secondary)
            let isVisible = store.isVisible(category.id)
            Button {
                withAnimation { store.toggle(category.id) }
            } label: {
                Image(systemName: isVisible ? "eye" : "eye.slash")
                    .foregroundStyle(isVisible ? Color.brand : Color.secondary)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(isVisible ? "\(category.name) 숨기기" : "\(category.name) 보이기")
        }
        .opacity(store.isVisible(category.id) ? 1 : 0.5)
        .frame(minHeight: 36)
        .contentShape(Rectangle())
    }

    private func requestDelete(_ category: EventCategory) {
        if store.eventCount(categoryID: category.id) == 0 {
            withAnimation { store.deleteCategory(id: category.id) }
        } else {
            pendingDelete = category
        }
    }

    private func fallbackName(for category: EventCategory) -> String {
        store.categories.first { $0.id != category.id }?.name ?? ""
    }
}

// MARK: - 카테고리 만들기 / 고치기

struct CategoryEditorSheet: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let editing: EventCategory?
    private let onSaved: (EventCategory) -> Void

    @State private var name: String
    @State private var colorHex: UInt32

    init(editing: EventCategory?, onSaved: @escaping (EventCategory) -> Void) {
        self.editing = editing
        self.onSaved = onSaved
        _name = State(initialValue: editing?.name ?? "")
        _colorHex = State(initialValue: editing?.colorHex ?? EventCategory.palette[0])
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private var isDuplicate: Bool {
        store.allCategories.contains { $0.name == trimmedName && $0.id != editing?.id }
    }

    private var canSave: Bool { !trimmedName.isEmpty && !isDuplicate }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("예: 운동, 알바, 동아리", text: $name)
                } header: {
                    Text("이름")
                } footer: {
                    if isDuplicate { Text("이미 있는 이름이에요.").foregroundStyle(Color.destructive) }
                }

                Section("색") {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(EventCategory.palette, id: \.self) { hex in
                            let isOn = hex == colorHex
                            Button {
                                colorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color.pastelFill(hex))
                                    .overlay(Circle().strokeBorder(Color.pastelMark(hex), lineWidth: isOn ? 3 : 1.5))
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        if isOn {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 14, weight: .heavy))
                                                .foregroundStyle(Color.pastelInk(hex))
                                        }
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("색 \(String(hex, radix: 16))")
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("미리 보기") {
                    HStack(spacing: 8) {
                        // 달력 막대처럼
                        Text(trimmedName.isEmpty ? "카테고리" : trimmedName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.pastelInk(colorHex))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.pastelFill(colorHex)))
                        CategoryChip(
                            category: EventCategory(name: trimmedName.isEmpty ? "카테고리" : trimmedName, colorHex: colorHex),
                            isOn: false
                        )
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .themedList()
            .navigationTitle(editing == nil ? "새 카테고리" : "카테고리 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save).disabled(!canSave)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        if var category = editing {
            category.name = trimmedName
            category.colorHex = colorHex
            store.updateCategory(category)
            onSaved(category)
        } else {
            let category = EventCategory(name: trimmedName, colorHex: colorHex)
            store.addCategory(category)
            onSaved(category)
        }
        dismiss()
    }
}

#Preview("카테고리 관리") {
    CategoryManagerView()
        .environment(ScheduleStore())
}
