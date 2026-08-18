import XCTest
@testable import TaskScheduler

final class CronExpressionTests: XCTestCase {
    private var calendar: Calendar { .current }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, second: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        comps.hour = hour; comps.minute = minute; comps.second = second
        return calendar.date(from: comps)!
    }

    /// 仅用于"应当解析成功"的用例；期望失败的场景直接断言 CronExpression.parse 的结果
    private func parse(_ expression: String) throws -> CronExpression {
        switch CronExpression.parse(expression) {
        case .success(let cron):
            return cron
        case .failure:
            throw CronExpression.ParseError.wrongFieldCount(0)
        }
    }

    // MARK: - 解析

    func testParseValidExpressions() throws {
        let cron = try parse("*/15 0-23 1,15 */2 1-5")
        XCTAssertEqual(cron.minute.allowed, Set([0, 15, 30, 45]))
        XCTAssertEqual(cron.hour.allowed, Set(0...23))
        XCTAssertEqual(cron.day.allowed, Set([1, 15]))
        XCTAssertEqual(cron.month.allowed, Set([1, 3, 5, 7, 9, 11]), "*/2 从下界 1 起步进")
        XCTAssertEqual(cron.weekday.allowed, Set(1...5))

        XCTAssertTrue(try parse("* * * * *").minute.isWildcard)
        XCTAssertEqual(try parse("5/20 * * * *").minute.allowed, Set([5, 25, 45]), "vixie 语义：5/20 = 5-59/20")
    }

    func testSundayAliasNormalized() throws {
        let cron = try parse("30 18 * * 7")
        XCTAssertEqual(cron.weekday.allowed, Set([0]))
    }

    func testParseInvalidExpressions() {
        if case .failure(let error) = CronExpression.parse("0 9 * *") {
            XCTAssertEqual(error, .wrongFieldCount(4))
        } else { XCTFail("应为段数错误") }

        if case .failure = CronExpression.parse("60 * * * *") {} else { XCTFail("分钟越界应报错") }
        if case .failure = CronExpression.parse("* 24 * * *") {} else { XCTFail("小时越界应报错") }
        if case .failure = CronExpression.parse("a * * * *") {} else { XCTFail("非数字应报错") }
        if case .failure = CronExpression.parse("1-60 * * * *") {} else { XCTFail("区间越界应报错") }
        if case .failure = CronExpression.parse("5-1 * * * *") {} else { XCTFail("区间倒置应报错") }
        if case .failure = CronExpression.parse("*/0 * * * *") {} else { XCTFail("步长为 0 应报错") }
    }

    // MARK: - next(after:)

    func testNextEveryMinute() throws {
        let cron = try parse("* * * * *")
        let after = date(2026, 8, 18, 10, 7, second: 30)
        XCTAssertEqual(cron.next(after: after), date(2026, 8, 18, 10, 8))
    }

    func testNextStepMinutes() throws {
        let cron = try parse("*/15 * * * *")
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 10, 7)), date(2026, 8, 18, 10, 15))
        // 恰好在触发点上也应返回下一轮
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 10, 15)), date(2026, 8, 18, 10, 30))
    }

    func testNextDailyAt9() throws {
        let cron = try parse("0 9 * * *")
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 8, 0)), date(2026, 8, 18, 9, 0))
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 10, 0)), date(2026, 8, 19, 9, 0))
    }

    func testNextSkipsWeekend() throws {
        // 前置断言：2026-08-21 是周五，08-24 是周一
        XCTAssertEqual(calendar.component(.weekday, from: date(2026, 8, 21)), 6)
        XCTAssertEqual(calendar.component(.weekday, from: date(2026, 8, 24)), 2)

        let cron = try parse("0 9 * * 1-5")
        let next = cron.next(after: date(2026, 8, 21, 10, 0))
        XCTAssertEqual(next, date(2026, 8, 24, 9, 0))
    }

    func testSundayAliasInNext() throws {
        // 前置断言：2026-08-23 是周日
        XCTAssertEqual(calendar.component(.weekday, from: date(2026, 8, 23)), 1)

        let cron = try parse("30 18 * * 7")
        XCTAssertEqual(cron.next(after: date(2026, 8, 21, 10, 0)), date(2026, 8, 23, 18, 30))
    }

    func testDayOrWeekdayBothRestricted() throws {
        // 前置断言：2026-08-24 是周一，2026-09-01 是周二
        XCTAssertEqual(calendar.component(.weekday, from: date(2026, 8, 24)), 2)
        XCTAssertEqual(calendar.component(.weekday, from: date(2026, 9, 1)), 3)

        // 日=1 与 周=1 同时受限：命中任一即可 → 下一个周一（08-24）早于下月 1 日（09-01）
        let cron = try parse("0 0 1 * 1")
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 0, 0)), date(2026, 8, 24, 0, 0))
        // 08-24 之后：仍是周一先到（08-31），再之后才是 09-01（日=1 命中，虽是周二）
        XCTAssertEqual(cron.next(after: date(2026, 8, 24, 0, 0)), date(2026, 8, 31, 0, 0))
        XCTAssertEqual(cron.next(after: date(2026, 8, 31, 0, 0)), date(2026, 9, 1, 0, 0))
    }

    func testFeb29OnlyFiresOnLeapYear() throws {
        let cron = try parse("0 0 29 2 *")
        XCTAssertEqual(cron.next(after: date(2026, 3, 1, 0, 0)), date(2028, 2, 29, 0, 0))
    }

    func testListAndRange() throws {
        let cron = try parse("0,30 9-17 * * *")
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 10, 7)), date(2026, 8, 18, 10, 30))
        // 17:30 是当天最后一轮，之后应跳到次日 09:00
        XCTAssertEqual(cron.next(after: date(2026, 8, 18, 17, 30)), date(2026, 8, 19, 9, 0))
    }

    // MARK: - matches(_:)

    func testMatches() throws {
        let step = try parse("*/15 * * * *")
        XCTAssertTrue(step.matches(date(2026, 8, 18, 10, 15)))
        XCTAssertFalse(step.matches(date(2026, 8, 18, 10, 16)))

        let workday = try parse("0 9 * * 1-5")
        // 2026-08-21 周五、2026-08-22 周六
        XCTAssertTrue(workday.matches(date(2026, 8, 21, 9, 0)))
        XCTAssertFalse(workday.matches(date(2026, 8, 22, 9, 0)))
    }

    // MARK: - 人类可读描述

    func testHumanDescription() throws {
        XCTAssertTrue(try parse("*/15 * * * *").humanDescription.contains("每 15 分钟"))
        XCTAssertTrue(try parse("* * * * *").humanDescription.contains("每分钟"))
        XCTAssertTrue(try parse("0 9 * * *").humanDescription.contains("09:00"))
        XCTAssertTrue(try parse("0 9 * * *").humanDescription.contains("每天"))
        XCTAssertTrue(try parse("0 9 * * 1-5").humanDescription.contains("工作日"))
        XCTAssertTrue(try parse("30 18 * * 0").humanDescription.contains("周日"))
    }

    func testParseErrorMessage() {
        if case .failure(let error) = CronExpression.parse("0 9 * *") {
            XCTAssertTrue(error.message.contains("5 段"))
        } else { XCTFail() }
        if case .failure(let error) = CronExpression.parse("0 25 * * *") {
            XCTAssertTrue(error.message.contains("时"))
        } else { XCTFail() }
    }
}
