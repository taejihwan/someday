import Foundation

/// 개발용 실행 옵션 (Debug 빌드에서만 동작)
///
/// 스크린샷 자동화나 Xcode 스킴의 Arguments에서 `-screen <이름>`을 넘기면
/// 그 화면이 열린 상태로 앱이 시작된다. 이때는 알림 권한 창을 띄우지 않고,
/// 저장된 데이터 대신 예시 데이터를 메모리에만 둔다 (`-persist YES`면 실제 저장소).
///
/// - `calendar`: 캘린더 (기본)
/// - `sidebar`: 사이드바 열림
/// - `add`: 새 일정 시트
/// - `payments`: 결제일 화면
/// - `edit`: 오늘 첫 일정 수정 시트
/// - `paymentsManage`: 결제일 화면의 관리 탭
/// - `categories`: 카테고리 관리
/// - `holiday`: 공휴일이 있는 달 (다음 공휴일로 이동해 선택)
/// - `day`: 날짜를 눌러 그날 일정이 열린 달력 / `todos`: 할 일 / `search`: 검색 / `settings`: 설정
/// - `sounds`: 알람 소리 고르기
enum DebugLaunch {
    enum Screen: String, CaseIterable {
        case calendar, day, sidebar, add, payments, edit, paymentsManage, categories, holiday, todos, search, settings, sounds, timetable, semester
    }

    static var screen: Screen? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "screen").flatMap(Screen.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-persist YES`: 스크린샷 모드에서도 예시 데이터 대신 실제 저장소를 쓴다
    static var forcesPersistence: Bool { flag("persist") }

    /// `-smokeAdd YES`: 시작할 때 "저장 확인용 일정"을 오늘 정오에 하나 추가한다
    /// (스크린샷 스크립트가 앱을 껐다 켠 뒤 그대로 있는지 보고 저장 기능을 확인)
    static var addsSmokeTestEvent: Bool { flag("smokeAdd") }

    /// 스크린샷 모드: 매번 같은 화면이 나오도록 예시 데이터를 메모리에만 둔다
    static var usesSampleData: Bool { (screen != nil && !forcesPersistence) || isRunningTests }

    /// 스크린샷을 찍는 중이면 알림 권한 창이 화면을 가리지 않게 한다
    static var skipsNotificationPrompt: Bool { screen != nil || forcesPersistence || addsSmokeTestEvent || isRunningTests }

    /// 단위 테스트가 앱을 띄워서 실행 중인지
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// 스크린샷·테스트 중에는 Face ID 잠금을 쓰지 않는다
    static var disablesLock: Bool { screen != nil || forcesPersistence || addsSmokeTestEvent || isRunningTests }

    private static func flag(_ key: String) -> Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: key)
        #else
        false
        #endif
    }
}
