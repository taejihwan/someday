import Foundation

/// 대한민국 공휴일 (관공서의 공휴일에 관한 규정 기준)
///
/// - 양력 공휴일: 신정, 삼일절, 어린이날, 현충일, 광복절, 개천절, 한글날, 성탄절
/// - 음력 공휴일: 설날(전날·당일·다음날), 부처님오신날, 추석(전날·당일·다음날)
///   2025~2030년은 발표된 날짜 표를 쓰고, 그 밖의 해는 Foundation 음력 달력으로 계산한다
///   (한국 음력과 드물게 하루 차이가 날 수 있음 → 표를 늘려서 해결)
/// - 대체공휴일: 설날·추석은 일요일이거나 다른 공휴일과 겹칠 때,
///   삼일절·어린이날·부처님오신날·광복절·개천절·한글날·성탄절은 토·일요일이거나 겹칠 때
///   그 뒤 첫 평일(공휴일 아닌 날)
/// - 선거일 등 그해에만 쉬는 날은 `oneOff`에 추가한다 (임시공휴일은 발표될 때마다 추가)
enum KoreanHolidays {
    struct Holiday: Equatable {
        let name: String
        let isSubstitute: Bool
    }

    private enum SubstituteRule {
        case noSubstitute
        case sundayOrOverlap        // 설날, 추석
        case weekendOrOverlap       // 삼일절, 어린이날 등
    }

    /// 음력 공휴일 양력 날짜 (설날 당일, 부처님오신날, 추석 당일) — 월, 일
    private static let lunarTable: [Int: (seollal: (Int, Int), buddha: (Int, Int), chuseok: (Int, Int))] = [
        2025: ((1, 29), (5, 5), (10, 6)),
        2026: ((2, 17), (5, 24), (9, 25)),
        2027: ((2, 7), (5, 13), (9, 15)),
        2028: ((1, 26), (5, 2), (10, 3)),
        2029: ((2, 13), (5, 20), (9, 22)),
        2030: ((2, 3), (5, 9), (9, 12)),
    ]

    /// 그해에만 쉬는 날 (선거일 등)
    private static let oneOff: [(year: Int, month: Int, day: Int, name: String)] = [
        (2026, 6, 3, "지방선거"),
        (2028, 4, 12, "국회의원선거"),
    ]

    /// 연도 + 시간대별 (날짜 키가 그 시간대의 0시라서)
    private static var cache: [String: [Date: [Holiday]]] = [:]
    private static let lock = NSLock()

    /// 그날의 공휴일 (없으면 빈 배열). day는 아무 시각이어도 된다.
    static func holidays(on day: Date, calendar: Calendar) -> [Holiday] {
        let start = calendar.startOfDay(for: day)
        return table(for: calendar.component(.year, from: start), calendar: calendar)[start] ?? []
    }

    /// 공휴일 이름 ("추석", "대체공휴일" 등). 여러 개면 " · "로 잇는다.
    static func name(on day: Date, calendar: Calendar) -> String? {
        let list = holidays(on: day, calendar: calendar)
        return list.isEmpty ? nil : list.map(\.name).joined(separator: " · ")
    }

    static func isHoliday(_ day: Date, calendar: Calendar) -> Bool {
        !holidays(on: day, calendar: calendar).isEmpty
    }

    // MARK: - 계산

    private static func table(for year: Int, calendar: Calendar) -> [Date: [Holiday]] {
        lock.lock()
        defer { lock.unlock() }
        let key = "\(year)-\(calendar.timeZone.identifier)"
        if let cached = cache[key] { return cached }
        let result = build(year: year, calendar: calendar)
        cache[key] = result
        return result
    }

    private static func build(year: Int, calendar: Calendar) -> [Date: [Holiday]] {
        var base: [Date: [(name: String, rule: SubstituteRule)]] = [:]

        func date(_ month: Int, _ day: Int) -> Date? {
            calendar.date(from: DateComponents(year: year, month: month, day: day))
        }
        func add(_ day: Date?, _ name: String, _ rule: SubstituteRule) {
            guard let day else { return }
            base[calendar.startOfDay(for: day), default: []].append((name, rule))
        }
        func addThreeDays(around center: Date?, _ name: String) {
            guard let center else { return }
            for offset in -1...1 {
                add(calendar.date(byAdding: .day, value: offset, to: center), name, .sundayOrOverlap)
            }
        }

        add(date(1, 1), "신정", .noSubstitute)
        add(date(3, 1), "삼일절", .weekendOrOverlap)
        add(date(5, 5), "어린이날", .weekendOrOverlap)
        add(date(6, 6), "현충일", .noSubstitute)
        add(date(8, 15), "광복절", .weekendOrOverlap)
        add(date(10, 3), "개천절", .weekendOrOverlap)
        add(date(10, 9), "한글날", .weekendOrOverlap)
        add(date(12, 25), "성탄절", .weekendOrOverlap)

        let lunar = lunarDates(year: year, calendar: calendar)
        addThreeDays(around: lunar.seollal, "설날")
        add(lunar.buddha, "부처님오신날", .weekendOrOverlap)
        addThreeDays(around: lunar.chuseok, "추석")

        for item in oneOff where item.year == year {
            add(date(item.month, item.day), item.name, .noSubstitute)
        }

        // 대체공휴일: 날짜 순서대로 보면서, 쉬는 날을 잃은 경우 그 뒤 첫 평일을 쉰다
        var result: [Date: [Holiday]] = base.mapValues { $0.map { Holiday(name: $0.name, isSubstitute: false) } }
        for day in base.keys.sorted() {
            let entries = base[day] ?? []
            let rules = entries.map(\.rule).filter { $0 != .noSubstitute }
            guard !rules.isEmpty else { continue }

            let weekday = calendar.component(.weekday, from: day)   // 1 일 ~ 7 토
            let lostToWeekend = weekday == 1 || (weekday == 7 && rules.contains(.weekendOrOverlap))
            let overlaps = entries.count > 1
            guard lostToWeekend || overlaps else { continue }

            var candidate = calendar.date(byAdding: .day, value: 1, to: day)!
            while isWeekend(candidate, calendar: calendar) || result[candidate] != nil {
                candidate = calendar.date(byAdding: .day, value: 1, to: candidate)!
            }
            result[candidate] = [Holiday(name: "대체공휴일", isSubstitute: true)]
        }
        return result
    }

    private static func isWeekend(_ day: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: day)
        return weekday == 1 || weekday == 7
    }

    /// 설날·부처님오신날·추석의 양력 날짜
    private static func lunarDates(year: Int, calendar: Calendar) -> (seollal: Date?, buddha: Date?, chuseok: Date?) {
        func date(_ pair: (Int, Int)) -> Date? {
            calendar.date(from: DateComponents(year: year, month: pair.0, day: pair.1))
        }
        if let known = lunarTable[year] {
            return (date(known.seollal), date(known.buddha), date(known.chuseok))
        }
        return (
            fromLunar(month: 1, day: 1, gregorianYear: year, calendar: calendar),
            fromLunar(month: 4, day: 8, gregorianYear: year, calendar: calendar),
            fromLunar(month: 8, day: 15, gregorianYear: year, calendar: calendar)
        )
    }

    /// 음력 날짜 → 양력 (표에 없는 해). 한국 시간 기준 중국 음력 달력을 쓴다.
    private static func fromLunar(month: Int, day: Int, gregorianYear: Int, calendar: Calendar) -> Date? {
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? calendar.timeZone
        // 그해 7월 1일이 속한 음력 해를 기준으로 (음력 1월 1일은 늘 양력 1~2월)
        guard let midYear = calendar.date(from: DateComponents(year: gregorianYear, month: 7, day: 1)) else { return nil }
        var components = lunar.dateComponents([.era, .year], from: midYear)
        components.month = month
        components.day = day
        components.isLeapMonth = false
        guard let result = lunar.date(from: components) else { return nil }
        let parts = calendar.dateComponents(in: lunar.timeZone, from: result)
        return calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))
    }
}
