import SwiftUI

/// 결제일까지 남은 기간 (링 그래프 + 막대 그래프)
struct PaymentsView: View {
    @Environment(ScheduleStore.self) private var store
    @State private var selectedID: UUID?

    private let today = Date.now

    var body: some View {
        let entries = store.paymentEntries(today: today)
        let total = entries.reduce(0) { $0 + $1.payment.amount }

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
        .navigationTitle("결제일")
        .navigationBarTitleDisplayMode(.inline)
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

#Preview {
    NavigationStack {
        PaymentsView()
    }
    .environment(ScheduleStore())
}
