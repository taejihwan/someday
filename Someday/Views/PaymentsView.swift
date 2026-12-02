import SwiftUI

/// 결제일 화면
/// - 현황: 결제일까지 남은 기간 (링 그래프 + 막대 그래프)
/// - 관리: 결제 추가 / 눌러서 수정 / 밀어서 삭제
struct PaymentsView: View {
    @Environment(ScheduleStore.self) private var store

    enum Tab: Hashable {
        case status, manage
    }

    @State private var tab: Tab
    @State private var selectedID: UUID?
    @State private var editing: Payment?
    @State private var showNew = false

    private let today = Date.now

    init(initialTab: Tab = .status) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("보기", selection: $tab) {
                Text("현황").tag(Tab.status)
                Text("관리").tag(Tab.manage)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            switch tab {
            case .status: statusTab
            case .manage: manageTab
            }
        }
        .navigationTitle("결제일")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showNew = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("결제 추가")
            }
        }
        .sheet(item: $editing) { payment in
            PaymentEditorSheet(editing: payment).environment(store)
        }
        .sheet(isPresented: $showNew) {
            PaymentEditorSheet(editing: nil).environment(store)
        }
    }

    // MARK: - 현황

    @ViewBuilder
    private var statusTab: some View {
        let entries = store.paymentEntries(today: today)
        let total = entries.reduce(0) { $0 + $1.payment.amount }

        if entries.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let hero = entries.first(where: { $0.id == selectedID }) ?? entries.first {
                        HeroCard(entry: hero)
                    }

                    HStack(alignment: .firstTextBaseline) {
                        Text("결제 일정").font(.headline)
                        Spacer()
                        Text("\(entries.count)건 · 월 \(total.formatted())원")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 8) {
                        ForEach(entries) { entry in
                            let isSelected = entry.id == (selectedID ?? entries.first?.id)
                            Button {
                                withAnimation { selectedID = entry.id }
                            } label: {
                                PaymentRow(entry: entry, isSelected: isSelected)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    // MARK: - 관리

    @ViewBuilder
    private var manageTab: some View {
        let sorted = store.payments.sorted { $0.dayOfMonth < $1.dayOfMonth }
        let total = sorted.reduce(0) { $0 + $1.amount }

        List {
            Section {
                ForEach(sorted) { payment in
                    Button {
                        editing = payment
                    } label: {
                        HStack(spacing: 12) {
                            Text("\(payment.dayOfMonth)일")
                                .font(.subheadline.bold())
                                .foregroundStyle(EventCategory.payment.color)
                                .frame(width: 40, alignment: .leading)
                            Text(payment.name)
                            Spacer()
                            Text(payment.amountText)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button("삭제", role: .destructive) {
                            withAnimation { store.deletePayment(id: payment.id) }
                        }
                    }
                }

                Button {
                    showNew = true
                } label: {
                    Label("결제 추가", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("매월 \(sorted.count)건 · 월 \(total.formatted())원")
            } footer: {
                Text("눌러서 수정하고, 왼쪽으로 밀어서 지워요. 결제일 하루 전 오전 9시에 알림이 와요.")
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "creditcard")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("등록된 결제가 없어요").font(.headline)
            Button("결제 추가") { showNew = true }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 결제 추가 / 수정

struct PaymentEditorSheet: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let editing: Payment?

    @State private var name: String
    @State private var dayOfMonth: Int
    @State private var amountText: String
    @State private var confirmDelete = false

    init(editing: Payment?) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _dayOfMonth = State(initialValue: editing?.dayOfMonth ?? Calendar.korean.component(.day, from: .now))
        _amountText = State(initialValue: editing.map { String($0.amount) } ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    /// 숫자만 남긴 금액 ("10,900" → 10900)
    private var amount: Int? { Int(amountText.filter(\.isNumber)) }
    private var canSave: Bool { !trimmedName.isEmpty && (amount ?? 0) > 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section("이름") {
                    TextField("예: 음악 스트리밍 구독", text: $name)
                }

                Section {
                    Picker("매월", selection: $dayOfMonth) {
                        ForEach(1...31, id: \.self) { day in
                            Text("\(day)일").tag(day)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 120)
                } header: {
                    Text("결제일")
                } footer: {
                    if dayOfMonth >= 29 {
                        Text("\(dayOfMonth)일이 없는 달은 그달 마지막 날에 결제돼요.")
                    }
                }

                Section("금액") {
                    HStack {
                        TextField("0", text: $amountText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                        Text("원")
                    }
                    if let amount, amount > 0 {
                        Text("\(amount.formatted())원")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if editing != nil {
                    Section {
                        Button("결제 삭제", role: .destructive) { confirmDelete = true }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle(editing == nil ? "결제 추가" : "결제 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save).disabled(!canSave)
                }
            }
            .confirmationDialog("이 결제를 삭제할까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("삭제", role: .destructive) {
                    if let editing { store.deletePayment(id: editing.id) }
                    dismiss()
                }
                Button("취소", role: .cancel) {}
            }
        }
    }

    private func save() {
        guard let amount else { return }
        if var payment = editing {
            payment.name = trimmedName
            payment.dayOfMonth = dayOfMonth
            payment.amount = amount
            store.updatePayment(payment)
        } else {
            store.addPayment(Payment(name: trimmedName, dayOfMonth: dayOfMonth, amount: amount))
        }
        dismiss()
    }
}

// MARK: - 링 그래프 카드

private struct HeroCard: View {
    let entry: PaymentEntry

    private var status: PaymentStatus { entry.status }

    var body: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: status.progress)
                    .stroke(status.barColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.4), value: status.progress)
                VStack(spacing: 0) {
                    Text(status.dDayText)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(status.textColor)
                    Text(status.leftText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 132, height: 132)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(entry.payment.name), 결제일까지 \(status.leftText), 결제 주기의 \(Int(status.progress * 100))% 지남")

            VStack(alignment: .leading, spacing: 6) {
                Text("다음 결제").font(.caption.bold()).foregroundStyle(.secondary)
                Text(entry.payment.name).font(.headline)
                Text(DateText.short.string(from: status.next)).font(.subheadline.weight(.medium))
                Text("매월 \(entry.payment.dayOfMonth)일 · \(entry.payment.amountText)")
                    .font(.subheadline)
                Text("지난 결제(\(DateText.monthDay.string(from: status.previous))) 이후 \(status.daysPassed)일 지남")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemBackground)))
    }
}

// MARK: - 막대 그래프 한 줄

private struct PaymentRow: View {
    let entry: PaymentEntry
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.payment.name).font(.system(size: 15, weight: .medium))
                Spacer()
                Text(entry.status.dDayText)
                    .font(.subheadline.bold())
                    .foregroundStyle(entry.status.textColor)
            }

            ProgressBar(progress: entry.status.progress, color: entry.status.barColor)

            HStack {
                Text("매월 \(entry.payment.dayOfMonth)일 · \(entry.payment.amountText)")
                Spacer()
                Text(DateText.short.string(from: entry.status.next))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isSelected ? Color.accentBlue : Color(.systemGray5), lineWidth: 2)
        )
        .contentShape(Rectangle())
    }
}

#Preview("결제 현황") {
    NavigationStack {
        PaymentsView()
    }
    .environment(ScheduleStore())
}

#Preview("결제 관리") {
    NavigationStack {
        PaymentsView(initialTab: .manage)
    }
    .environment(ScheduleStore())
}
