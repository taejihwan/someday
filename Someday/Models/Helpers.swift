import SwiftUI

extension Calendar {
    /// 일요일 시작, 한국어 달력
    static let korean: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ko_KR")
        calendar.firstWeekday = 1
        return calendar
    }()

    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date))!
    }

    func date(inMonthOf date: Date, clampedDay day: Int) -> Date {
        let first = startOfMonth(for: date)
        let count = range(of: .day, in: .month, for: first)?.count ?? 28
        return self.date(byAdding: .day, value: min(max(day, 1), count) - 1, to: first)!
    }

    func daysBetween(_ from: Date, _ to: Date) -> Int {
        dateComponents([.day], from: startOfDay(for: from), to: startOfDay(for: to)).day ?? 0
    }

    func daysInMonth(of month: Date) -> [Date] {
        let first = startOfMonth(for: month)
        let count = range(of: .day, in: .month, for: first)?.count ?? 30
        return (0..<count).compactMap { self.date(byAdding: .day, value: $0, to: first) }
    }

    /// 달력 칸 배열. 1일 앞과 말일 뒤 빈칸은 nil
    func monthGrid(for month: Date) -> [Date?] {
        let first = startOfMonth(for: month)
        let leading = (component(.weekday, from: first) - firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        cells += daysInMonth(of: month).map { Optional($0) }
        while cells.count % 7 != 0 { cells.append(nil) }
        return cells
    }
}

enum DateText {
    private static func make(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = format
        return formatter
    }

    static let month = make("yyyy년 M월")
    static let dayTitle = make("M월 d일 EEEE")
    static let short = make("M월 d일 (E)")
    static let monthDay = make("M월 d일")
    static let weekday = make("E")
    static let time = make("HH:mm")
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// 라이트/다크 모드에 따라 다른 색
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }

    // MARK: 테마 "깔끔한 생산성"
    // UI UX Pro Max의 Productivity Tool 추천: Flat Design + Micro-interactions, 청록(집중) + 주황(행동).
    // 화면에서는 아래 이름(역할)만 쓰고 색 값을 직접 쓰지 않는다. 글자는 두 모드 모두 대비 4.5:1 이상.

    /// 화면 바탕 (아주 옅은 민트 / 청록빛 검정)
    static let appBackground = adaptive(light: 0xF0FDFA, dark: 0x0A1412)
    /// 카드·목록 줄 바탕
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x13201D)
    /// 고르지 않은 칩, 보조 버튼 바탕
    static let surfaceMuted = adaptive(light: 0xE6F2F0, dark: 0x1B2A27)
    /// 카드 테두리, 구분선 (다크 모드에서도 보이게)
    static let hairline = adaptive(light: 0xCDE7E3, dark: 0x2A433F)
    /// 주 색: 링크, 선택, 아이콘, 진행 (흰 바탕 대비 5.5:1)
    static let brand = adaptive(light: 0x0F766E, dark: 0x2DD4BF)
    /// brand 위 글자
    static let onBrand = adaptive(light: 0xFFFFFF, dark: 0x042F2E)
    /// 행동 색: 새 일정 추가처럼 가장 중요한 버튼 하나
    static let action = adaptive(light: 0xEA580C, dark: 0xFB923C)
    /// action 위 글자·아이콘
    static let onAction = adaptive(light: 0xFFFFFF, dark: 0x1C0A00)
    /// 제목 글자 (짙은 청록 / 아주 옅은 민트)
    static let ink = adaptive(light: 0x134E4A, dark: 0xE6FFFA)
    /// 보조 글자
    static let inkMuted = adaptive(light: 0x475569, dark: 0x9FB3B0)

    /// 선택된 날짜 동그라미, 선택된 칩 배경
    static let selectionFill = brand
    /// selectionFill 위 글자색
    static let selectionText = onBrand
    /// 곧 다가옴 (D-2, 결제 3일 전)
    static let warningText = adaptive(light: 0xB35500, dark: 0xFFA05A)
    /// 삭제, 오류
    static let destructive = adaptive(light: 0xDC2626, dark: 0xF87171)
    /// 일요일·공휴일 숫자
    static let holidayText = adaptive(light: 0xC8283F, dark: 0xFF6B7F)
    /// 토요일 숫자
    static let saturdayText = adaptive(light: 0x2563EB, dark: 0x7FA2FF)
    /// 오늘 날짜 동그라미
    static let todayFill = adaptive(light: 0xCCFBF1, dark: 0x134E4A)
    /// 오늘 날짜 숫자
    static let todayText = adaptive(light: 0x0F766E, dark: 0x5EEAD4)
}

// MARK: - 눌림 반응 (micro-interaction)

/// 누르는 동안 살짝 흐려지고 작아지는 버튼 (0.12초, 레이아웃은 그대로, 동작 줄이기 설정이면 크기 변화 없음)
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
}

// MARK: - 목록 바탕

extension View {
    /// List·Form 바탕을 테마 색으로 (줄은 카드 색)
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.appBackground)
    }
}
