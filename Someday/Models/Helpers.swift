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

    // MARK: 테마 "라벤더 파스텔"
    // UI UX Pro Max의 Soft UI(대비를 높인 파스텔) 방식: 파스텔은 채우는 곳에만, 글자·아이콘은 같은 계열의 진한 색.
    // 바탕은 Calendar & Scheduling 추천 슬레이트(라이트) / 짙은 회색(다크).
    // 화면에서는 아래 이름(역할)만 쓰고 색 값을 직접 쓰지 않는다. 글자는 두 모드 모두 대비 4.5:1 이상.

    /// 화면 바탕 (슬레이트 / 짙은 회색)
    static let appBackground = adaptive(light: 0xF8FAFC, dark: 0x121212)
    /// 카드·목록 줄 바탕
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x1E1E1E)
    /// 고르지 않은 칩, 보조 버튼 바탕
    static let surfaceMuted = adaptive(light: 0xF1F5F9, dark: 0x2A2A2A)
    /// 카드 테두리, 구분선 (다크 모드에서도 보이게)
    static let hairline = adaptive(light: 0xE2E8F0, dark: 0x333333)
    /// 주 색 글자·아이콘: 링크, 화살표, 선택 표시 (진한 라벤더 / 다크에서는 파스텔 라벤더)
    static let brand = adaptive(light: 0x4F3FB0, dark: 0xCFC6FF)
    /// 주 색 채움: 선택한 날짜, 선택한 칩, 뱃지 (파스텔 라벤더)
    static let brandFill = adaptive(light: 0xE4DEFF, dark: 0xD9D1FF)
    /// brandFill 위 글자
    static let onBrandFill = adaptive(light: 0x3B2F8F, dark: 0x2A2170)
    /// 진한 주 색 위 글자 (brand를 채움으로 쓸 때)
    static let onBrand = adaptive(light: 0xFFFFFF, dark: 0x1E1A3A)
    /// 행동 색 채움: 새 일정 추가처럼 가장 중요한 버튼 하나 (파스텔 피치)
    static let action = adaptive(light: 0xFFDCC8, dark: 0xFFD1B8)
    /// action 위 글자·아이콘 (진한 피치)
    static let onAction = adaptive(light: 0x9A3412, dark: 0x7C2D12)
    /// 제목 글자
    static let ink = adaptive(light: 0x1E293B, dark: 0xF4F4F5)
    /// 보조 글자
    static let inkMuted = adaptive(light: 0x475569, dark: 0xA1A1AA)

    /// 선택된 날짜 동그라미, 선택된 칩 배경
    static let selectionFill = brandFill
    /// selectionFill 위 글자색
    static let selectionText = onBrandFill
    /// 곧 다가옴 (D-2, 결제 3일 전) — 피치 계열의 진한 색
    static let warningText = adaptive(light: 0xC2410C, dark: 0xFDBA8C)
    /// 삭제, 오류
    static let destructive = adaptive(light: 0xDC2626, dark: 0xF87171)
    /// 일요일·공휴일 숫자
    static let holidayText = adaptive(light: 0xC8283F, dark: 0xFF6B7F)
    /// 토요일 숫자
    static let saturdayText = adaptive(light: 0x2563EB, dark: 0x7FA2FF)
    /// 오늘 날짜 동그라미 (선택 전, 아주 옅은 라벤더)
    static let todayFill = adaptive(light: 0xF1EEFF, dark: 0x2B2547)
    /// 오늘 날짜 숫자
    static let todayText = brand

    // MARK: 파스텔 변환 (카테고리·결제 색)

    /// 진한 기본색(hex)에서 파스텔 채움·진한 글자색을 만든다.
    /// 사용자가 고른 색(저장된 hex)은 그대로 두고 화면에서만 파스텔로 보여 준다.
    static func pastelFill(_ hex: UInt32) -> Color {
        adaptive(light: blend(hex, 0xFFFFFF, 0.74), dark: blend(hex, 0x1E1E1E, 0.55))
    }
    /// pastelFill 위 글자 (라이트는 기본색을 어둡게, 다크는 밝게)
    static func pastelInk(_ hex: UInt32) -> Color {
        adaptive(light: blend(hex, 0x000000, 0.38), dark: blend(hex, 0xFFFFFF, 0.62))
    }
    /// 작은 점·막대 그래프처럼 바탕 위에 바로 놓이는 색 (조금 부드럽게)
    static func pastelMark(_ hex: UInt32) -> Color {
        adaptive(light: blend(hex, 0xFFFFFF, 0.2), dark: blend(hex, 0xFFFFFF, 0.3))
    }

    /// a와 b를 t(0~1) 비율로 섞은 색
    static func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func ch(_ v: UInt32, _ shift: UInt32) -> Double { Double((v >> shift) & 0xFF) }
        func mix(_ shift: UInt32) -> UInt32 { UInt32((ch(a, shift) * (1 - t) + ch(b, shift) * t).rounded()) }
        return (mix(16) << 16) | (mix(8) << 8) | mix(0)
    }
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
