import Foundation

/// 定时调度器：与系统时钟的分钟边界对齐，每分钟回调一次。
/// 睡眠唤醒后的错过补跑属于 T10 的范围；本类只保证"醒着的时候每分钟不漏不重"。
final class CronScheduler {
    private var timer: Timer?
    private var lastFiredMinute: Date?

    /// 开始调度；重复调用安全。`onMinute` 收到的是秒为 0 的当前分钟时刻。
    func start(onMinute: @escaping (Date) -> Void) {
        guard timer == nil else { return }

        let timer = Timer(
            fire: Self.nextMinuteBoundary(after: Date()),
            interval: 60,
            repeats: true
        ) { [weak self] _ in
            guard let self,
                  let minute = Self.floorToMinute(Date()),
                  minute != self.lastFiredMinute else { return }
            self.lastFiredMinute = minute
            onMinute(minute)
        }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Internals

    static func floorToMinute(_ date: Date, calendar: Calendar = .current) -> Date? {
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return calendar.date(from: comps)
    }

    private static func nextMinuteBoundary(after date: Date, calendar: Calendar = .current) -> Date {
        guard let floored = floorToMinute(date, calendar: calendar),
              let next = calendar.date(byAdding: .minute, value: 1, to: floored) else {
            return date.addingTimeInterval(60)
        }
        return next
    }
}
