import SwiftUI
import UniformTypeIdentifiers

/// 설정: 잠금, 백업 내보내기·가져오기, 기본 캘린더 가져오기, 앱 정보
struct SettingsView: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(AppLock.self) private var lock

    @State private var exportDocument: BackupDocument?
    @State private var exportName = ""
    @State private var showImporter = false
    @State private var pendingBackup: BackupFile?
    @State private var message: String?
    @State private var showCategories = false

    /// 설정 하나를 바꾸는 Binding (store.apply로 저장)
    private func preference<Value>(_ keyPath: WritableKeyPath<Preferences, Value>) -> Binding<Value> {
        Binding(
            get: { store.preferences[keyPath: keyPath] },
            set: { newValue in
                var updated = store.preferences
                updated[keyPath: keyPath] = newValue
                store.apply(updated)
            }
        )
    }

    private var reminderSection: some View {
        Section {
            Picker("일정 기본 알림", selection: preference(\.eventReminderMinutes)) {
                ForEach(Preferences.reminderChoices, id: \.self) { minutes in
                    Text(minutes.map { EventAlarm.offsetText($0) } ?? "끔").tag(minutes)
                }
            }
            Toggle("결제일 하루 전 알림", isOn: preference(\.paymentReminderEnabled))
            if store.preferences.paymentReminderEnabled {
                Picker("결제 알림 시각", selection: preference(\.paymentReminderHour)) {
                    ForEach(0..<24, id: \.self) { hour in
                        Text(hour < 12 ? "오전 \(hour == 0 ? 12 : hour)시" : "오후 \(hour == 12 ? 12 : hour - 12)시").tag(hour)
                    }
                }
            }
        } header: {
            Text("알림")
        } footer: {
            Text("알람을 따로 켠 일정은 기본 알림 대신 알람이 울려요. 하루 종일 일정은 그날 오전 9시를 기준으로 알려요.")
        }
    }

    private var calendarDisplaySection: some View {
        Section("달력") {
            Toggle("월요일부터 시작", isOn: preference(\.weekStartsOnMonday))
            Toggle("음력 날짜 보기", isOn: preference(\.showLunarDates))
        }
    }

    private var lockSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { lock.isEnabled },
                set: { newValue in Task { await lock.setEnabled(newValue) } }
            )) {
                Label("\(lock.biometryName) 잠금", systemImage: lock.biometryName == "Face ID" ? "faceid" : "lock")
            }
            .disabled(!lock.isAvailable && !lock.isEnabled)
        } header: {
            Text("잠금")
        } footer: {
            Text(lock.isAvailable
                 ? "켜 두면 앱을 열 때마다 \(lock.biometryName)로 확인해요. 앱 전환 화면에서도 일정이 가려져요."
                 : "이 기기에 암호가 설정돼 있지 않아 잠금을 쓸 수 없어요.")
        }
    }

    private var categorySection: some View {
        Section {
            Button {
                showCategories = true
            } label: {
                Label("카테고리 관리", systemImage: "tag")
            }
        } footer: {
            Text("카테고리를 만들고, 이름·색을 바꾸고, 달력에서 숨길 수 있어요.")
        }
    }

    /// 가장 최근 자동 백업 시각
    private var lastAutoBackup: Date? {
        AutoBackup.files().first.flatMap {
            try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        }
    }

    private var backupSection: some View {
        Section {
            Toggle(isOn: preference(\.autoBackup)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("자동 백업")
                    if store.preferences.autoBackup, let lastAutoBackup {
                        Text("최근 백업 \(DateText.short.string(from: lastAutoBackup)) \(DateText.time.string(from: lastAutoBackup))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button {
                exportBackup()
            } label: {
                Label("백업 내보내기 (JSON)", systemImage: "square.and.arrow.up")
            }
            Button {
                showImporter = true
            } label: {
                Label("백업 가져오기", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("백업")
        } footer: {
            Text("일정, 결제, 할 일, 카테고리, 설정을 JSON 파일 하나로 저장해요. 파일 앱, iCloud Drive 등에 보관했다가 새 기기에서 가져올 수 있어요. 가져오면 지금 데이터는 백업 내용으로 바뀌어요.\n자동 백업은 하루 한 번 '파일 앱 → 나의 iPhone → Someday → Backups'에 최근 \(AutoBackup.keepCount)개를 남겨요. 앱을 지우면 같이 지워지니 중요한 백업은 다른 곳에도 옮겨 두세요.")
        }
    }

    private var calendarSection: some View {
        Section {
            Toggle(isOn: Binding(get: { store.preferences.exportToSystemCalendar }, set: { setExport($0) })) {
                Label("iPhone 캘린더에 보내기", systemImage: "calendar.badge.checkmark")
            }
            if store.preferences.exportToSystemCalendar {
                Toggle("결제일도 보내기", isOn: preference(\.exportPayments))
            }
            NavigationLink {
                CalendarImportView()
            } label: {
                Label("iPhone 캘린더에서 가져오기", systemImage: "calendar.badge.plus")
            }
        } header: {
            Text("iPhone 캘린더")
        } footer: {
            Text("보내기를 켜면 기본 캘린더 앱에 'Someday' 캘린더를 만들어 앞으로 1년 치 일정을 넣어 둬요. 위젯·Siri·Apple Watch에서도 보여요. 고치는 건 Someday에서 해 주세요(캘린더 앱에서 고친 내용은 다시 덮여요). 끄면 그 캘린더를 지워요.\n가져오기는 기본 캘린더의 일정을 Someday로 복사해요.")
        }
    }

    /// 내보내기 켜기(권한 요청 후 바로 보내기)·끄기(Someday 캘린더 지우기)
    private func setExport(_ isOn: Bool) {
        Task { @MainActor in
            let exporter = CalendarExporter.shared
            if isOn {
                guard await exporter.requestAccess() else {
                    message = "캘린더 권한이 없어요. 설정 앱 → 개인정보 보호 및 보안 → 캘린더에서 Someday를 '전체 접근'으로 바꿔 주세요."
                    return
                }
                var updated = store.preferences
                updated.exportToSystemCalendar = true
                store.apply(updated)
                if let count = exporter.sync(store) {
                    message = "iPhone 캘린더의 'Someday' 캘린더에 일정 \(count)개를 넣었어요."
                } else {
                    message = "iPhone 캘린더에 쓰지 못했어요. 잠시 뒤 다시 해 주세요."
                }
            } else {
                var updated = store.preferences
                updated.exportToSystemCalendar = false
                store.apply(updated)
                exporter.removeCalendar()
            }
        }
    }

    private var infoSection: some View {
        Section("앱 정보") {
            LabeledContent("버전", value: AppInfo.versionText)
            LabeledContent("저장된 일정", value: "\(store.events.count)개")
            LabeledContent("결제", value: "\(store.payments.count)개")
            LabeledContent("할 일", value: "\(store.todos.count)개")
        }
    }

    // Xcode 26 컴파일러가 한 덩어리 body를 시간 안에 검사하지 못해서 섹션·대화상자를 나눠 둔다
    var body: some View {
        withDialogs(sectionList)
    }

    private var sectionList: some View {
        List {
            reminderSection
            calendarDisplaySection
            lockSection
            categorySection
            backupSection
            calendarSection
            infoSection
        }
        .listStyle(.insetGrouped)
        .themedList()
        .sheet(isPresented: $showCategories) {
            CategoryManagerView().environment(store)
        }
        .navigationTitle("설정")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 파일 내보내기·가져오기, 가져오기 확인
    private func withDialogs<Content: View>(_ content: Content) -> some View {
        let withFiles = content
            .fileExporter(
                isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
                document: exportDocument,
                contentType: .json,
                defaultFilename: exportName
            ) { result in
                switch result {
                case .success: message = "백업 파일을 저장했어요."
                case .failure(let error): message = "저장하지 못했어요: \(error.localizedDescription)"
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                readBackup(result)
            }
            .confirmationDialog(
                "백업을 가져올까요?",
                isPresented: Binding(get: { pendingBackup != nil }, set: { if !$0 { pendingBackup = nil } }),
                titleVisibility: .visible,
                presenting: pendingBackup
            ) { backup in
                Button("지금 데이터를 백업으로 바꾸기", role: .destructive) {
                    backup.apply(to: store)
                    message = "백업을 가져왔어요. (\(backup.summary))"
                }
                Button("취소", role: .cancel) {}
            } message: { backup in
                Text("\(DateText.short.string(from: backup.exportedAt)) 백업: \(backup.summary)\n지금 앱에 있는 데이터는 지워져요.")
            }
        return withAlerts(withFiles)
    }

    /// 결과·잠금 오류 알림
    private func withAlerts<Content: View>(_ content: Content) -> some View {
        content
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("확인", role: .cancel) {}
            }
            .alert(lock.errorMessage ?? "", isPresented: Binding(get: { lock.errorMessage != nil }, set: { if !$0 { lock.errorMessage = nil } })) {
                Button("확인", role: .cancel) {}
            }
    }

    private func exportBackup() {
        let backup = BackupFile(store: store)
        do {
            exportDocument = BackupDocument(data: try backup.encoded())
            exportName = backup.fileName
        } catch {
            message = "백업 파일을 만들지 못했어요: \(error.localizedDescription)"
        }
    }

    private func readBackup(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            // 파일 앱에서 고른 파일은 접근 권한을 잠깐 받아야 읽을 수 있다
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            pendingBackup = try BackupFile.decode(try Data(contentsOf: url))
        } catch let error as BackupFile.BackupError {
            message = error.localizedDescription
        } catch is DecodingError {
            message = "백업 파일 형식이 맞지 않아요."
        } catch {
            message = "파일을 읽지 못했어요: \(error.localizedDescription)"
        }
    }
}

/// 버전과 빌드 번호 (빌드 번호는 IPA 워크플로가 실행 번호로 자동 증가)
enum AppInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-" }
    static var versionText: String { "\(version) (\(build))" }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(ScheduleStore())
    .environment(AppLock(disabled: true))
}
