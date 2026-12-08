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
        .background(Color.appBackground)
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
        let monthly = entries.reduce(0) { $0 + $1.payment.monthlyAmount }

        if entries.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let hero = entries.first(where: { $0.id == selectedID }) ?? entries.first {
                        HeroCard(entry: hero) {
                            withAnimation { store.togglePaid(paymentID: hero.payment.id, today: today) }
                        }
                    }

                    HStack(alignment: .firstTextBaseline) {
                        Text("결제 일정").font(.headline)
                        Spacer()
                        Text("\(entries.count)건 · 월 \(monthly.formatted())원 · 연 \((monthly * 12).formatted())원")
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
        let sorted = store.payments.sorted {
            ($0.isYearly ? 1 : 0, $0.dayOfMonth) < ($1.isYearly ? 1 : 0, $1.dayOfMonth)
        }
        let monthly = sorted.reduce(0) { $0 + $1.monthlyAmount }
        let yearly = sorted.reduce(0) { $0 + $1.yearlyAmount }

        List {
            Section {
                ForEach(sorted) { payment in
                    Button {
                        editing = payment
                    } label: {
                        HStack(spacing: 12) {
                            Text(shortDay(payment))
                                .font(.subheadline.bold())
                                .foregroundStyle(Color.brand)
                                .frame(width: 48, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(payment.name)
                                if !payment.memo.isEmpty || payment.isYearly {
                                    Text([payment.isYearly ? "매년" : nil, payment.memo.isEmpty ? nil : payment.memo]
                                        .compactMap { $0 }.joined(separator: " · "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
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
                Text("\(sorted.count)건 · 월 \(monthly.formatted())원 · 연 \(yearly.formatted())원")
            } footer: {
                Text("눌러서 수정하고, 왼쪽으로 밀어서 지워요. 결제일 하루 전 오전 9시에 알림이 와요 (결제 완료로 표시한 회차는 빼고). 매년 결제는 12로 나눠 월 합계에 넣어요.")
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
    }

    /// 목록 왼쪽 날짜: "5일" 또는 "3/5"
    private func shortDay(_ payment: Payment) -> String {
        switch payment.cycle {
        case .monthly: "\(payment.dayOfMonth)일"
        case .yearly(let month): "\(month)/\(payment.dayOfMonth)"
        }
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
    @State private var isYearly: Bool
    @State private var yearlyMonth: Int
    @State private var memo: String
    /// nil이면 기본 색
    @State private var colorHex: UInt32?
    @State private var confirmDelete = false

    init(editing: Payment?) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _dayOfMonth = State(initialValue: editing?.dayOfMonth ?? Calendar.korean.component(.day, from: .now))
        _amountText = State(initialValue: editing.map { $0.amount.formatted() } ?? "")
        _colorHex = State(initialValue: editing?.colorHex)
        var month = Calendar.korean.component(.month, from: .now)
        if case .yearly(let saved)? = editing?.cycle { month = saved }
        _isYearly = State(initialValue: editing?.isYearly ?? false)
        _yearlyMonth = State(initialValue: month)
        _memo = State(initialValue: editing?.memo ?? "")
    }

    private var cycle: PaymentCycle { isYearly ? .yearly(month: yearlyMonth) : .monthly }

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
                    Picker("주기", selection: $isYearly) {
                        Text("매월").tag(false)
                        Text("매년").tag(true)
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 0) {
                        if isYearly {
                            Picker("월", selection: $yearlyMonth) {
                                ForEach(1...12, id: \.self) { month in
                                    Text("\(month)월").tag(month)
                                }
                            }
                            .pickerStyle(.wheel)
                        }
                        Picker("일", selection: $dayOfMonth) {
                            ForEach(1...31, id: \.self) { day in
                                Text("\(day)일").tag(day)
                            }
                        }
                        .pickerStyle(.wheel)
                    }
                    .frame(height: 120)
                } header: {
                    Text("결제일")
                } footer: {
                    if dayOfMonth >= 29 {
                        Text("\(dayOfMonth)일이 없는 달은 그달 마지막 날에 결제돼요.")
                    } else if isYearly {
                        Text("매년 \(yearlyMonth)월 \(dayOfMonth)일에 결제돼요.")
                    }
                }

                Section("금액") {
                    HStack {
                        TextField("0", text: $amountText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            // 입력하는 대로 쉼표를 넣어 큰 금액도 바로 읽히게 (10900 → 10,900)
                            .onChange(of: amountText) { _, newValue in
                                let digits = newValue.filter(\.isNumber)
                                let formatted = Int(digits).map { $0.formatted() } ?? ""
                                if formatted != newValue { amountText = formatted }
                            }
                        Text("원")
                    }
                }

                Section {
                    PaymentColorPicker(colorHex: $colorHex)
                } header: {
                    Text("그래프 색")
                } footer: {
                    Text(colorHex == nil ? "기본: 라벤더, 결제일 3일 전부터 피치" : "결제일이 가까워지면 D-day 글자가 피치색으로 바뀌어요.")
                }

                Section {
                    TextField("예: 신한카드, 자동이체", text: $memo)
                } header: {
                    Text("메모 (결제 수단 등)")
                }

                if editing != nil {
                    Section {
                        Button("결제 삭제", role: .destructive) { confirmDelete = true }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .themedList()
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
            payment.cycle = cycle
            payment.memo = memo.trimmingCharacters(in: .whitespaces)
            payment.colorHex = colorHex
            store.updatePayment(payment)
        } else {
            store.addPayment(Payment(name: trimmedName, dayOfMonth: dayOfMonth, amount: amount,
                                     cycle: cycle, memo: memo.trimmingCharacters(in: .whitespaces),
                                     colorHex: colorHex))
        }
        dismiss()
    }
}

// MARK: - 그래프 색 고르기

/// 기본(자동) + 카테고리와 같은 색 목록에서 고른다
struct PaymentColorPicker: View {
    @Binding var colorHex: UInt32?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            swatch(nil)
            ForEach(EventCategory.palette, id: \.self) { swatch($0) }
        }
        .padding(.vertical, 4)
    }

    private func swatch(_ hex: UInt32?) -> some View {
        let isOn = hex == colorHex
        return Button {
            colorHex = hex
        } label: {
            ZStack {
                if let hex {
                    Circle().fill(Color.pastelMark(hex))
                } else {
                    // 기본: 청록 → 주황으로 바뀌는 것을 반반으로
                    Circle().fill(Color.pastelMark(PaymentStatus.defaultColorHex))
                        .overlay(
                            Circle().trim(from: 0.5, to: 1).fill(Color.pastelMark(PaymentStatus.soonColorHex))
                                .rotationEffect(.degrees(-45))
                        )
                }
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 34, height: 34)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(hex == nil ? "기본 색" : "색 \(String(hex!, radix: 16))")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: - 링 그래프 카드

private struct HeroCard: View {
    let entry: PaymentEntry
    var onTogglePaid: () -> Void = {}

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
                        .font(.title.bold())
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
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
                Text("\(entry.payment.cycleText) · \(entry.payment.amountText)")
                    .font(.subheadline)
                Text("지난 결제(\(DateText.monthDay.string(from: status.previous))) 이후 \(status.daysPassed)일 지남")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !entry.payment.memo.isEmpty {
                    Text(entry.payment.memo)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button(action: onTogglePaid) {
                    Label(status.isPaid ? "결제 완료 취소" : "결제 완료로 표시",
                          systemImage: status.isPaid ? "checkmark.circle.fill" : "circle")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(status.isPaid ? Color.secondary : Color.brand)
                .padding(.top, 4)
                .accessibilityHint("이번 회차 결제 알림을 끄거나 다시 켜요")
                .sensoryFeedback(.success, trigger: status.isPaid)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.surface))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.hairline))
    }
}

// MARK: - 막대 그래프 한 줄

private struct PaymentRow: View {
    let entry: PaymentEntry
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.payment.name).font(.subheadline.weight(.medium))
                Spacer()
                Text(entry.status.dDayText)
                    .font(.subheadline.bold())
                    .foregroundStyle(entry.status.textColor)
            }

            ProgressBar(progress: entry.status.progress, color: entry.status.barColor)

            HStack {
                Text("\(entry.payment.cycleText) · \(entry.payment.amountText)")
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
                .strokeBorder(isSelected ? Color.brand : Color.hairline, lineWidth: isSelected ? 2 : 1)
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
