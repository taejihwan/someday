import Foundation

/// 자동 백업: 하루 한 번, 앱이 백그라운드로 갈 때 Documents/Backups에 백업 JSON을 만든다
///
/// - 파일 앱 → 나의 iPhone → Someday → Backups 에서 보인다 (Info.plist의 UIFileSharingEnabled)
/// - 그날 파일이 이미 있으면 다시 만들지 않는다 (실수로 지운 뒤 덮어쓰지 않도록)
/// - 최근 `keepCount`개만 남기고 오래된 것부터 지운다
/// - 일정·결제·할 일이 하나도 없으면 만들지 않는다
enum AutoBackup {
    static let keepCount = 7
    private static let prefix = "someday-auto-"

    static var defaultFolder: URL {
        URL.documentsDirectory.appendingPathComponent("Backups", isDirectory: true)
    }

    /// 오늘 백업이 없으면 만든다. 만든 파일 주소 (안 만들었으면 nil)
    @discardableResult
    static func runIfNeeded(store: ScheduleStore, folder: URL = defaultFolder, now: Date = .now) throws -> URL? {
        guard !(store.events.isEmpty && store.payments.isEmpty && store.todos.isEmpty) else { return nil }
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)

        let url = folder.appendingPathComponent(prefix + ScheduleStore.keyText(now, calendar: store.calendar) + ".json")
        guard !fileManager.fileExists(atPath: url.path) else { return nil }
        try BackupFile(store: store, now: now).encoded().write(to: url, options: .atomic)
        try prune(folder: folder)
        return url
    }

    /// 자동 백업 파일들, 새것부터
    static func files(in folder: URL = defaultFolder) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names
            .filter { $0.hasPrefix(prefix) && $0.hasSuffix(".json") }
            .sorted(by: >)   // 이름에 날짜(yyyy-MM-dd)가 있어서 글자 순 = 날짜 순
            .map { folder.appendingPathComponent($0) }
    }

    private static func prune(folder: URL) throws {
        for old in files(in: folder).dropFirst(keepCount) {
            try FileManager.default.removeItem(at: old)
        }
    }
}
