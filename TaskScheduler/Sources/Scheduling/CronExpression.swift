import Foundation

/// 标准 5 段式 cron 表达式（分 时 日 月 周），支持 `*`、`*/n`、`a-b`、`a-b/n`、逗号列表及其组合。
/// 周字段 0 与 7 均表示周日；日与周同时受限时按标准 cron 语义取"或"。
struct CronExpression: Equatable {
    let raw: String
    let minute: CronField    // 0-59
    let hour: CronField      // 0-23
    let day: CronField       // 1-31
    let month: CronField     // 1-12
    let weekday: CronField   // 0-6（已把 7 归一为 0）

    // MARK: - 解析

    enum ParseError: Error, Equatable {
        case wrongFieldCount(Int)
        case invalidField(index: Int, reason: String)

        var message: String {
            switch self {
            case .wrongFieldCount(let count):
                return "表达式应为 5 段（分 时 日 月 周），当前 \(count) 段"
            case .invalidField(let index, let reason):
                let names = ["分", "时", "日", "月", "周"]
                return "第 \(index + 1) 段（\(names[index])）无效：\(reason)"
            }
        }
    }

    static func parse(_ expression: String) -> Result<CronExpression, ParseError> {
        let tokens = expression.split(whereSeparator: \.isWhitespace).map(String.init)
        guard tokens.count == 5 else { return .failure(.wrongFieldCount(tokens.count)) }

        let fields: [(ClosedRange<Int>, String)] = [
            (0...59, tokens[0]), (0...23, tokens[1]),
            (1...31, tokens[2]), (1...12, tokens[3]), (0...7, tokens[4]),
        ]
        var parsed: [CronField] = []
        for (index, (range, token)) in fields.enumerated() {
            do {
                var field = try CronField(range: range, token: token)
                if index == 4 { field = field.normalizedSunday() }
                parsed.append(field)
            } catch let error as FieldError {
                return .failure(.invalidField(index: index, reason: error.reason))
            } catch {
                return .failure(.invalidField(index: index, reason: token))
            }
        }
        return .success(CronExpression(
            raw: expression,
            minute: parsed[0], hour: parsed[1], day: parsed[2],
            month: parsed[3], weekday: parsed[4]))
    }

    // MARK: - 匹配

    /// 某时刻（分钟粒度、秒为 0）是否命中
    func matches(_ date: Date, calendar: Calendar = .current) -> Bool {
        let comps = calendar.dateComponents([.minute, .hour, .day, .month, .weekday], from: date)
        guard let minuteValue = comps.minute, let hourValue = comps.hour,
              let dayValue = comps.day, let monthValue = comps.month,
              let weekdayValue = comps.weekday else { return false }
        return month.allowed.contains(monthValue)
            && dayMatches(dayValue: dayValue, cronWeekday: (weekdayValue - 1) % 7)
            && hour.allowed.contains(hourValue)
            && minute.allowed.contains(minuteValue)
    }

    /// 严格晚于 after 的下一次触发时间；找不到（理论上仅搜索上限耗尽）返回 nil。
    /// 从分钟粒度逐级跳过不匹配的月/日/时/分，避免逐分钟扫描。
    func next(after date: Date, calendar: Calendar = .current) -> Date? {
        let units: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .weekday]

        // 秒归零后的下一个整分钟
        guard var candidate = calendar.nextDate(
            after: date,
            matching: DateComponents(second: 0),
            matchingPolicy: .nextTime) else { return nil }

        for _ in 0..<100_000 {
            let comps = calendar.dateComponents(units, from: candidate)

            if !month.allowed.contains(comps.month ?? -1) {
                guard let next = calendar.date(byAdding: .month, value: 1, to: candidate),
                      let advanced = calendar.date(from: dayStart(of: next, units: units, calendar: calendar, firstOfMonth: true))
                else { return nil }
                candidate = advanced
                continue
            }

            if !dayMatches(
                dayValue: comps.day ?? -1,
                cronWeekday: ((comps.weekday ?? 1) - 1) % 7) {
                guard let next = calendar.date(byAdding: .day, value: 1, to: candidate),
                      let advanced = calendar.date(from: dayStart(of: next, units: units, calendar: calendar, firstOfMonth: false))
                else { return nil }
                candidate = advanced
                continue
            }

            if !hour.allowed.contains(comps.hour ?? -1) {
                guard let next = calendar.date(byAdding: .hour, value: 1, to: candidate),
                      let advanced = calendar.date(from: hourStart(of: next, units: units, calendar: calendar))
                else { return nil }
                candidate = advanced
                continue
            }

            if !minute.allowed.contains(comps.minute ?? -1) {
                guard let next = calendar.date(byAdding: .minute, value: 1, to: candidate) else { return nil }
                candidate = next
                continue
            }

            return candidate
        }
        return nil
    }

    // MARK: - 人类可读描述

    /// 常见表达式的中文描述；组合过于复杂时回退为原文
    var humanDescription: String {
        let weekdayNames = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let sortedMinutes = minute.allowed.sorted()
        let sortedHours = hour.allowed.sorted()

        // 日期范围
        var scope: String
        if month.isWildcard && day.isWildcard && weekday.isWildcard {
            scope = "每天"
        } else if day.isWildcard && month.isWildcard {
            if weekday.allowed == Set(1...5) {
                scope = "工作日"
            } else if weekday.allowed.count == 1, let w = weekday.allowed.first {
                scope = "每\(weekdayNames[w])"
            } else if let step = weekday.step {
                scope = "每隔 \(step) 天（按周）"
            } else {
                scope = weekday.allowed.sorted().map { weekdayNames[$0] }.joined(separator: "、")
            }
        } else if weekday.isWildcard && month.isWildcard && day.allowed.count == 1, let d = day.allowed.first {
            scope = "每月 \(d) 日"
        } else {
            scope = "特定日期"
        }

        // 时间部分
        var time: String
        if let step = minute.step, hour.isWildcard {
            time = "每 \(step) 分钟"
        } else if minute.isWildcard && hour.isWildcard {
            time = "每分钟"
        } else if hour.isWildcard {
            time = "每小时的 \(sortedMinutes.map { "\($0) 分" }.joined(separator: "、"))"
        } else if let step = hour.step {
            time = "每 \(step) 小时的第 \(sortedMinutes.map(String.init).joined(separator: "、")) 分"
        } else {
            let combos = sortedHours.flatMap { h in
                sortedMinutes.map { String(format: "%02d:%02d", h, $0) }
            }
            if combos.count <= 4 {
                time = combos.joined(separator: "、")
            } else {
                time = "\(combos.prefix(4).joined(separator: "、")) 等多个时刻"
            }
        }

        if time.hasPrefix("每") { return time }
        return "\(scope) \(time)"
    }

    // MARK: - Internals

    /// 标准 cron 语义：日与周其中一个为 * 时按各自匹配；两者都受限时命中任一即可
    private func dayMatches(dayValue: Int, cronWeekday: Int) -> Bool {
        switch (day.isWildcard, weekday.isWildcard) {
        case (true, true): return true
        case (true, false): return weekday.allowed.contains(cronWeekday)
        case (false, true): return day.allowed.contains(dayValue)
        case (false, false): return day.allowed.contains(dayValue) || weekday.allowed.contains(cronWeekday)
        }
    }

    /// 重置到日级起点（当月/当日 00:00）
    private func dayStart(of date: Date, units: Set<Calendar.Component>, calendar: Calendar, firstOfMonth: Bool) -> DateComponents {
        var comps = calendar.dateComponents(units, from: date)
        comps.second = 0
        comps.minute = 0
        comps.hour = 0
        if firstOfMonth { comps.day = 1 }
        return comps
    }

    /// 重置到小时级起点（当小时 0 分）
    private func hourStart(of date: Date, units: Set<Calendar.Component>, calendar: Calendar) -> DateComponents {
        var comps = calendar.dateComponents(units, from: date)
        comps.second = 0
        comps.minute = 0
        return comps
    }
}

// MARK: - CronField

extension CronExpression {
    struct CronField: Equatable {
        /// 展开后的全部命中值
        let allowed: Set<Int>
        /// 原始 token 是否为 `*`（决定 日/周 的"或"语义）
        let isWildcard: Bool
        /// 整段为 `*/n` 形式时的步长，用于人类可读描述
        let step: Int?

        init(allowed: Set<Int>, isWildcard: Bool, step: Int?) {
            self.allowed = allowed
            self.isWildcard = isWildcard
            self.step = step
        }

        init(range: ClosedRange<Int>, token: String) throws {
            guard !token.isEmpty else { throw FieldError.invalid("空字段") }
            isWildcard = (token == "*")
            if token.hasPrefix("*/") {
                let suffix = token.dropFirst(2)
                if let n = Int(suffix), n >= 1 {
                    step = n
                } else {
                    throw FieldError.invalid(token)
                }
            } else {
                step = nil
            }

            var values = Set<Int>()
            for part in token.split(separator: ",").map(String.init) {
                let pieces = part.split(separator: "/").map(String.init)
                guard pieces.count <= 2, !pieces[0].isEmpty else { throw FieldError.invalid(part) }

                let strideStep: Int
                if pieces.count == 2 {
                    guard let s = Int(pieces[1]), s >= 1 else { throw FieldError.invalid(part) }
                    strideStep = s
                } else {
                    strideStep = 1
                }

                let base = pieces[0]
                if base == "*" {
                    values.formUnion(stride(from: range.lowerBound, through: range.upperBound, by: strideStep))
                    continue
                }

                if base.contains("-") {
                    let bounds = base.split(separator: "-").map(String.init)
                    guard bounds.count == 2,
                          let start = Int(bounds[0]), let end = Int(bounds[1]),
                          range.contains(start), range.contains(end), start <= end
                    else { throw FieldError.invalid(part) }
                    values.formUnion(stride(from: start, through: end, by: strideStep))
                    continue
                }

                guard let value = Int(base), range.contains(value) else { throw FieldError.invalid(part) }
                if pieces.count == 2 {
                    // vixie 语义：`5/2` 等价于 `5-59/2`
                    values.formUnion(stride(from: value, through: range.upperBound, by: strideStep))
                } else {
                    values.insert(value)
                }
            }
            allowed = values
        }

        /// 周字段归一化：7 → 0（都表示周日）
        func normalizedSunday() -> CronField {
            CronField(
                allowed: Set(allowed.map { $0 == 7 ? 0 : $0 }),
                isWildcard: isWildcard,
                step: step)
        }
    }

    struct FieldError: Error {
        let reason: String
        static func invalid(_ reason: String) -> FieldError { FieldError(reason: reason) }
    }
}
