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

    static let accentBlue = Color(hex: 0x1F55E0)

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

    /// 선택된 날짜 동그라미, 선택된 버튼 배경 (다크 모드에서는 밝게 뒤집음)
    static let selectionFill = adaptive(light: 0x141B2D, dark: 0xEEF2FA)
    /// selectionFill 위 글자색
    static let selectionText = adaptive(light: 0xFFFFFF, dark: 0x141B2D)
    /// 일요일·공휴일 숫자
    static let holidayText = adaptive(light: 0xC8283F, dark: 0xFF6B7F)
    /// 오늘 날짜 동그라미
    static let todayFill = adaptive(light: 0xE6EDFF, dark: 0x1E2B4D)
    /// 오늘 날짜 숫자 (다크 모드에서는 조금 밝은 파랑)
    static let todayText = adaptive(light: 0x1F55E0, dark: 0x7FA2FF)
}
