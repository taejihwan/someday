import Foundation

/// 개발용 실행 옵션 (Debug 빌드에서만 동작)
///
/// 스크린샷 자동화나 Xcode 스킴의 Arguments에서 `-screen <이름>`을 넘기면
/// 그 화면이 열린 상태로 앱이 시작된다. 이때는 알림 권한 창을 띄우지 않는다.
///
/// - `calendar`: 캘린더 (기본)
/// - `sidebar`: 사이드바 열림
/// - `add`: 새 일정 시트
/// - `payments`: 결제일 화면
/// - `edit`: 오늘 첫 일정 수정 시트
/// - `paymentsManage`: 결제일 화면의 관리 탭
/// - `categories`: 카테고리 관리
/// - `holiday`: 공휴일이 있는 달 (다음 공휴일로 이동해 선택)
enum DebugLaunch {
    enum Screen: String, CaseIterable {
        case calendar, sidebar, add, payments, edit, paymentsManage, categories, holiday
    }

    static var screen: Screen? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "screen").flatMap(Screen.init(rawValue:))
        #else
        nil
        #endif
    }

    /// 스크린샷을 찍는 중이면 알림 권한 창이 화면을 가리지 않게 한다
    static var skipsNotificationPrompt: Bool { screen != nil }
}
