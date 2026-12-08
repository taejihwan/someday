import Foundation

/// 한 줄 입력을 일정으로 바꾼다 ("내일 오후 3시 팀플", "매주 월수 9시 전공 수업", "12월 25일 종일 여행")
///
/// 알아듣는 말 (나머지 글자는 제목이 된다)
/// - 날짜: 오늘·내일·모레·글피, (이번 주·다음 주) 월요일, 12월 25일, 12/25, 25일
/// - 시각: 오전·오후·아침·낮·저녁·밤·새벽 + 3시 / 3시 30분 / 3시 반, 15:30. "3시~5시", "3시부터 5시까지"는 끝 시각까지
///   (오전·오후가 없고 1~6시면 오후로 본다)
/// - 종일: "종일", "하루 종일"
/// - 반복: 매일, 매주 월수(요일 여러 개), 격주 화, 매월 15일, 매년, 음력(매년과 함께), "12월 31일까지"는 종료일
enum QuickInputParser {
    struct Result: Equatable {
        var title: String
        var start: Date
        var isAllDay = false
        var endTime: Date?
        var recurrence: Recurrence?
    }

    static func parse(_ input: String, now: Date, calendar: Calendar) -> Result? {
        var text = " " + input.trimmingCharacters(in: .whitespacesAndNewlines) + " "
        guard text.trimmingCharacters(in: .whitespaces).isEmpty == false else { return nil }
        let today = calendar.startOfDay(for: now)

        // 1) 반복 종료일 "12월 31일까지" (날짜보다 먼저 떼어 낸다)
        var until: Date?
        if let match = take(#"(\d{1,2})\s*월\s*(\d{1,2})\s*일\s*까지"#, from: &text) {
            until = upcoming(month: match[1], day: match[2], from: today, calendar: calendar)
        }

        // 2) 반복
        var recurrence: Recurrence?
        let weekdayChars = "일월화수목금토"
        if take(#"매일"#, from: &text) != nil {
            recurrence = Recurrence(frequency: .daily)
        } else if let match = take(#"(매주|격주)\s*([월화수목금토일](?:\s*[,·/]?\s*[월화수목금토일])*(?=\s|요일|\d|$))?(?:요일)?"#, from: &text) {
            var days = Set<Int>()
            for char in match[2] where weekdayChars.contains(char) {
                if let index = weekdayChars.firstIndex(of: char) {
                    days.insert(weekdayChars.distance(from: weekdayChars.startIndex, to: index) + 1)
                }
            }
            recurrence = Recurrence(frequency: .weekly, interval: match[1] == "격주" ? 2 : 1, weekdays: days)
        } else if let match = take(#"매월\s*(\d{1,2})\s*일"#, from: &text) {
            recurrence = Recurrence(frequency: .monthly)
            text = " \(match[1])일 " + text   // 시작 날짜로도 쓴다
        } else if take(#"매월"#, from: &text) != nil {
            recurrence = Recurrence(frequency: .monthly)
        } else if take(#"매년"#, from: &text) != nil {
            recurrence = Recurrence(frequency: .yearly)
        }
        if take(#"음력"#, from: &text) != nil, recurrence?.frequency == .yearly {
            recurrence?.lunar = true
        }

        // 3) 종일
        let isAllDay = take(#"(하루\s*)?종일"#, from: &text) != nil

        // 4) 시각 (끝 시각 먼저: "3시~5시", "3시부터 5시까지")
        let timePattern = #"(오전|오후|아침|낮|저녁|밤|새벽)?\s*(\d{1,2})\s*시\s*(?:(\d{1,2})\s*분|(반))?"#
        var startTime: (hour: Int, minute: Int)?
        var endTimeParts: (hour: Int, minute: Int)?
        if let match = take(timePattern + #"\s*(?:~|-|부터)\s*"# + timePattern + #"\s*(?:까지)?\s*(?:에)?"#, from: &text) {
            startTime = time(period: match[1], hour: match[2], minute: match[3], half: match[4])
            // 끝 시각에 오전·오후가 없으면 시작과 같은 쪽으로
            let endPeriod = match[5].isEmpty ? match[1] : match[5]
            endTimeParts = time(period: endPeriod, hour: match[6], minute: match[7], half: match[8])
            if let start = startTime, var end = endTimeParts, end.hour * 60 + end.minute <= start.hour * 60 + start.minute, end.hour < 12 {
                end.hour += 12
                endTimeParts = end
            }
        } else if let match = take(timePattern + #"\s*(?:에)?"#, from: &text) {
            startTime = time(period: match[1], hour: match[2], minute: match[3], half: match[4])
        } else if let match = take(#"(\d{1,2}):(\d{2})\s*(?:에)?"#, from: &text) {
            startTime = (min(Int(match[1]) ?? 0, 23), min(Int(match[2]) ?? 0, 59))
        }

        // 5) 날짜
        var day: Date?
        let isLunar = recurrence?.lunar == true
        if take(#"오늘"#, from: &text) != nil {
            day = today
        } else if take(#"내일"#, from: &text) != nil {
            day = calendar.date(byAdding: .day, value: 1, to: today)
        } else if take(#"모레"#, from: &text) != nil {
            day = calendar.date(byAdding: .day, value: 2, to: today)
        } else if take(#"글피"#, from: &text) != nil {
            day = calendar.date(byAdding: .day, value: 3, to: today)
        } else if let match = take(#"(\d{1,2})\s*월\s*(\d{1,2})\s*일"#, from: &text) {
            // "매년 음력 8월 15일"이면 음력 날짜 → 가장 가까운 양력 날짜
            day = isLunar
                ? upcomingLunar(month: Int(match[1]) ?? 1, day: Int(match[2]) ?? 1, from: today, calendar: calendar)
                : upcoming(month: match[1], day: match[2], from: today, calendar: calendar)
        } else if let match = take(#"(?<![\d:])(\d{1,2})/(\d{1,2})(?![\d/])"#, from: &text) {
            day = upcoming(month: match[1], day: match[2], from: today, calendar: calendar)
        } else if let match = take(#"(이번\s*주|다음\s*주)?\s*([월화수목금토일])요일"#, from: &text) {
            if let index = weekdayChars.firstIndex(of: Character(match[2])) {
                let weekday = weekdayChars.distance(from: weekdayChars.startIndex, to: index) + 1
                day = weekdayDate(weekday, nextWeek: match[1].contains("다음"), thisWeek: match[1].contains("이번"),
                                  from: today, calendar: calendar)
            }
        } else if let match = take(#"(?<![\d월])(\d{1,2})\s*일(?!\s*(?:마다|동안))"#, from: &text) {
            let dayNumber = Int(match[1]) ?? 1
            var parts = calendar.dateComponents([.year, .month], from: today)
            parts.day = dayNumber
            if let candidate = calendar.date(from: parts), candidate >= today {
                day = candidate
            } else if let next = calendar.date(byAdding: .month, value: 1, to: today) {
                var nextParts = calendar.dateComponents([.year, .month], from: next)
                nextParts.day = dayNumber
                day = calendar.date(from: nextParts)
            }
        }

        // 반복인데 날짜가 없으면: 매주는 고른 요일 중 가장 가까운 날, 그 밖에는 오늘
        if day == nil, let recurrence, recurrence.frequency == .weekly, !recurrence.weekdays.isEmpty {
            day = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
                .first { recurrence.weekdays.contains(calendar.component(.weekday, from: $0)) }
        }
        let baseDay = day ?? today

        // 6) 시작 시각 조립 (시각이 없으면 오전 9시)
        let hour = isAllDay ? 0 : (startTime?.hour ?? 9)
        let minute = isAllDay ? 0 : (startTime?.minute ?? 0)
        guard let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: baseDay) else { return nil }
        let end = endTimeParts.flatMap { calendar.date(bySettingHour: $0.hour, minute: $0.minute, second: 0, of: baseDay) }

        // 매일·매주는 종료일이 꼭 있어야 해서, 없으면 12주 뒤로
        if var rule = recurrence {
            if let until {
                rule.until = until
            } else if rule.frequency == .daily || rule.frequency == .weekly {
                rule.until = calendar.date(byAdding: .weekOfYear, value: 12, to: start)
            }
            recurrence = rule
        }

        let title = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",.·-~")))
        return Result(title: title.isEmpty ? "새 일정" : title, start: start, isAllDay: isAllDay,
                      endTime: isAllDay ? nil : end, recurrence: recurrence)
    }

    // MARK: - 도우미

    /// 처음 맞는 부분을 찾아 글에서 지우고, 묶음별 글자를 돌려준다 (없는 묶음은 "")
    private static func take(_ pattern: String, from text: inout String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        let groups = (0..<match.numberOfRanges).map { index -> String in
            guard let range = Range(match.range(at: index), in: text) else { return "" }
            return String(text[range])
        }
        if let whole = Range(match.range, in: text) {
            text.replaceSubrange(whole, with: " ")
        }
        return groups
    }

    private static func time(period: String, hour: String, minute: String, half: String) -> (hour: Int, minute: Int) {
        var h = min(Int(hour) ?? 0, 24)
        let m = half.isEmpty ? min(Int(minute) ?? 0, 59) : 30
        switch period {
        case "오후", "저녁", "밤":
            if h < 12 { h += 12 }
        case "낮":
            if h <= 6 { h += 12 }
        case "오전", "아침", "새벽":
            if h == 12 { h = 0 }
        default:
            if (1...6).contains(h) { h += 12 }   // "3시 팀플"은 보통 오후
        }
        return (h % 24, m)
    }

    /// 오늘 이후 가장 가까운 month월 day일 (지났으면 내년)
    private static func upcoming(month: String, day: String, from today: Date, calendar: Calendar) -> Date? {
        guard let m = Int(month), let d = Int(day), (1...12).contains(m), (1...31).contains(d) else { return nil }
        let year = calendar.component(.year, from: today)
        if let date = calendar.date(from: DateComponents(year: year, month: m, day: d)), date >= today { return date }
        return calendar.date(from: DateComponents(year: year + 1, month: m, day: d))
    }

    /// 오늘 이후 가장 가까운, 음력 month월 day일인 양력 날짜 (윤달 제외, 최대 400일 안에서)
    private static func upcomingLunar(month: Int, day: Int, from today: Date, calendar: Calendar) -> Date? {
        (0..<400).lazy
            .compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
            .first { date in
                guard let lunar = LunarDate(date, calendar: calendar) else { return false }
                return !lunar.isLeapMonth && lunar.month == month && lunar.day == day
            }
    }

    /// 요일 → 날짜. 그냥 "금요일"은 오늘 포함 가장 가까운 금요일, "다음 주"는 다음 주의 그 요일
    private static func weekdayDate(_ weekday: Int, nextWeek: Bool, thisWeek: Bool, from today: Date, calendar: Calendar) -> Date? {
        if nextWeek || thisWeek {
            guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start,
                  let base = calendar.date(byAdding: .weekOfYear, value: nextWeek ? 1 : 0, to: weekStart)
            else { return nil }
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: base) }
                .first { calendar.component(.weekday, from: $0) == weekday }
        }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
            .first { calendar.component(.weekday, from: $0) == weekday }
    }
}
