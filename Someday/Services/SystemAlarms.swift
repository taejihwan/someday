import Foundation
import SwiftUI

#if canImport(AlarmKit)
import AlarmKit
import ActivityKit

/// iOS 26의 AlarmKit으로 "진짜 알람"을 건다.
/// 시계 앱 알람처럼 무음 모드·집중 모드에서도 울리고, 화면에 "끄기" 버튼이 뜬다.
/// (AlarmKit이 없는 SDK로 빌드하거나 iOS 26 미만이면 ReminderScheduler가 알림 소리로 대신 울린다)
@available(iOS 26.0, *)
struct SomedayAlarmMetadata: AlarmMetadata {
    var title: String
}

@available(iOS 26.0, *)
enum SystemAlarms {
    /// 처음 한 번 알람 권한을 묻는다
    static func authorize() async -> Bool {
        let manager = AlarmManager.shared
        switch manager.authorizationState {
        case .authorized: return true
        case .denied: return false
        case .notDetermined: return (try? await manager.requestAuthorization()) == .authorized
        @unknown default: return false
        }
    }

    /// 예약된 Someday 알람을 모두 지우고 새 목록으로 다시 건다. 권한이 없으면 false
    static func replaceAll(with alarms: [ScheduledAlarm]) async -> Bool {
        let manager = AlarmManager.shared
        // 알람을 켠 일정이 없으면 권한을 묻지 않는다 (지울 것도 없음)
        if alarms.isEmpty && manager.authorizationState != .authorized { return true }
        guard await authorize() else { return false }
        if let existing = try? manager.alarms {
            for alarm in existing { try? manager.cancel(id: alarm.id) }
        }
        for item in alarms.prefix(60) {
            let alert = AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: item.title),
                stopButton: AlarmButton(text: "끄기", textColor: .white, systemImageName: "stop.circle")
            )
            let attributes = AlarmAttributes<SomedayAlarmMetadata>(
                presentation: AlarmPresentation(alert: alert),
                metadata: SomedayAlarmMetadata(title: item.title),
                tintColor: Color(hex: 0x7B6CF6)
            )
            let sound: AlertConfiguration.AlertSound =
                AlarmSoundLibrary.sound(id: item.soundID).fileName.map { .named($0) } ?? .default
            let configuration = AlarmManager.AlarmConfiguration.alarm(
                schedule: .fixed(item.fireDate),
                attributes: attributes,
                sound: sound
            )
            _ = try? await manager.schedule(id: UUID(), configuration: configuration)
        }
        return true
    }
}
#endif

/// 이 기기에서 AlarmKit(진짜 알람)을 쓸 수 있는지
enum AlarmSupport {
    static var hasSystemAlarms: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    /// AlarmKit으로 알람을 걸고 성공 여부를 돌려준다 (못 쓰면 false → 알림으로 대신)
    static func scheduleSystemAlarms(_ alarms: [ScheduledAlarm]) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            return await SystemAlarms.replaceAll(with: alarms)
        }
        #endif
        return false
    }
}
