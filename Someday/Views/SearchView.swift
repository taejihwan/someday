import SwiftUI

/// 일정·결제·할 일 검색. 결과를 누르면 달력에서 그 날짜를 연다.
struct SearchView: View {
    @Environment(ScheduleStore.self) private var store

    var onSelectDay: (Date) -> Void = { _ in }
    var initialQuery = ""

    @State private var query = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        let results = store.search(query)

        VStack(spacing: 0) {
            searchField
            resultList(results)
        }
        .background(Color.appBackground)
        .navigationTitle("검색")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if query.isEmpty { query = initialQuery }
            // 화면이 열리면 바로 입력할 수 있게 (스크린샷 모드는 결과가 보이도록 키보드 없이)
            if initialQuery.isEmpty { isFocused = true }
        }
    }

    /// 화면 위에 늘 보이는 검색칸 (스크롤하지 않아도 됨)
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("일정, 결제, 할 일 검색", text: $query)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                    isFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel("지우기")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.surface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func resultList(_ results: [ScheduleStore.SearchResult]) -> some View {
        List {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("일정 제목, 카테고리, 결제 이름·메모, 할 일에서 찾아요.")
                    .foregroundStyle(.secondary)
            } else if results.isEmpty {
                Text("'\(query)'에 맞는 결과가 없어요.")
                    .foregroundStyle(.secondary)
            } else {
                section("일정", results.filter { $0.kind == .event })
                section("결제", results.filter { $0.kind == .payment })
                section("할 일", results.filter { $0.kind == .todo })
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .scrollDismissesKeyboard(.immediately)
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [ScheduleStore.SearchResult]) -> some View {
        if !items.isEmpty {
            Section("\(title) \(items.count)") {
                ForEach(items) { result in
                    Button {
                        if let date = result.date { onSelectDay(date) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: icon(result.kind))
                                .foregroundStyle(result.category?.color ?? Color.brand)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title).foregroundStyle(.primary)
                                Text(result.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if result.date != nil {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(result.date == nil)
                }
            }
        }
    }

    private func icon(_ kind: ScheduleStore.SearchResult.Kind) -> String {
        switch kind {
        case .event: "calendar"
        case .payment: "creditcard"
        case .todo: "checklist"
        }
    }
}

#Preview {
    NavigationStack {
        SearchView(initialQuery: "수업")
    }
    .environment(ScheduleStore())
}
