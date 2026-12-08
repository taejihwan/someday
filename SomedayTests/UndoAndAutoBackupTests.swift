import Foundation
import Testing
@testable import Someday

@Suite("되돌리기·자동 백업")
struct UndoAndAutoBackupTests {
    @Test("일정·결제·할 일을 지운 뒤 되돌리기")
    func undoDeletes() {
        let store = emptyStore()
        let lecture = weeklyLecture()
        store.add(lecture)
        store.delete(eventID: lecture.id, on: date(2026, 12, 9), scope: .thisOnly)
        #expect(store.undoSnapshot?.message == "'전공 수업' 일정을 지웠어요")
        store.undo()
        #expect(store.event(id: lecture.id)?.skippedDays.isEmpty == true)
        #expect(store.undoSnapshot == nil)

        let payment = Payment(name: "음악", dayOfMonth: 5, amount: 1)
        store.addPayment(payment)
        store.deletePayment(id: payment.id)
        #expect(store.payments.isEmpty)
        store.undo()
        #expect(store.payments.map(\.id) == [payment.id])

        store.addTodo(TodoItem(title: "끝낸 일", isDone: true))
        store.clearDoneTodos()
        #expect(store.undoSnapshot?.message == "완료한 할 일 1개를 지웠어요")
        store.undo()
        #expect(store.todos.map(\.title) == ["끝낸 일"])
    }

    @Test("되돌리기 안내는 그 안내일 때만 닫힘")
    func clearUndo() {
        let store = emptyStore()
        store.addTodo(TodoItem(title: "a"))
        store.deleteTodo(id: store.todos[0].id)
        let first = store.undoSnapshot?.id
        store.addTodo(TodoItem(title: "b"))
        store.deleteTodo(id: store.todos[0].id)
        store.clearUndo(id: first)
        #expect(store.undoSnapshot != nil)
        store.clearUndo()
        #expect(store.undoSnapshot == nil)
    }

    @Test("자동 백업: 하루 한 번, 빈 데이터는 건너뛰고, 7개만 남김")
    func autoBackup() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("someday-auto-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = emptyStore()
        #expect(try AutoBackup.runIfNeeded(store: store, folder: folder, now: date(2026, 12, 1, 20)) == nil)

        store.add(weeklyLecture())
        let first = try AutoBackup.runIfNeeded(store: store, folder: folder, now: date(2026, 12, 1, 20))
        #expect(first?.lastPathComponent == "someday-auto-2026-12-01.json")
        #expect(try AutoBackup.runIfNeeded(store: store, folder: folder, now: date(2026, 12, 1, 23)) == nil)

        for day in 2...10 {
            try AutoBackup.runIfNeeded(store: store, folder: folder, now: date(2026, 12, day, 20))
        }
        let names = AutoBackup.files(in: folder).map(\.lastPathComponent)
        #expect(names.count == 7)
        #expect(names.first == "someday-auto-2026-12-10.json")
        #expect(names.last == "someday-auto-2026-12-04.json")

        let restored = try BackupFile.decode(Data(contentsOf: folder.appendingPathComponent(names[0])))
        #expect(restored.events.count == 1)
    }

    @Test("백업에 설정도 들어가고, 가져오면 설정도 바뀐다 (보내기 켜짐은 그대로)")
    func backupSettings() throws {
        let store = emptyStore()
        var prefs = store.preferences
        prefs.eventReminderMinutes = nil
        prefs.weekStartsOnMonday = true
        prefs.paymentReminderHour = 21
        store.apply(prefs)
        let data = try BackupFile(store: store).encoded()

        let other = emptyStore()
        var otherPrefs = other.preferences
        otherPrefs.exportToSystemCalendar = true
        other.apply(otherPrefs)
        try BackupFile.decode(data).apply(to: other)
        #expect(other.preferences.eventReminderMinutes == nil)
        #expect(other.preferences.weekStartsOnMonday)
        #expect(other.preferences.paymentReminderHour == 21)
        #expect(other.preferences.exportToSystemCalendar)
        #expect(other.calendar.firstWeekday == 2)
    }
}
