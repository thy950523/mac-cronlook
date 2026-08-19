import SwiftUI

// MARK: - 手绘墨线图标库
//
// 与 App 图标同风格的线框图标：24×24 视窗、统一墨色、
// 2px 圆头（Round Cap & Join）笔画。坐标刻意保留轻微偏斜与
// 偏心（±0.5pt），让线条像马克笔手稿而非几何制图。

struct SketchIcon: View {
    enum Name {
        case tasks        // 任务（清单板 + 勾）
        case clock        // 历史 / 定时
        case sliders      // 设置
        case server       // MCP
        case gear         // 执行引擎 / 任务配置
        case pulse        // 服务健康
        case plug         // Agent 接入
        case chart        // 活动统计
        case list         // 工具目录
        case bell         // 通知
        case info         // 关于
        case question     // 帮助
        case warning      // 错误提示
        case folder       // 筛选
        case doc          // 文档
        case copy         // 复制
        case search       // 搜索
        case terminal     // Shell
        case code         // Python
        case globe        // HTTP
        case hand         // 手动触发
        case plus         // 新建
        case play         // 启用 / 执行
        case pause        // 禁用
        case pencil       // 编辑
        case trash        // 删除
        case bolt         // 立即执行
        case broom        // 清理
        case refresh      // 重新检测
        case check        // 已完成 / 校验通过
        case xmark        // 关闭 / 失败
        case chevronDown  // 展开下拉
        case chevronLeft  // 返回
        case arrowRight   // 查看更多
    }

    let name: Name
    var size: CGFloat = 16
    var weight: CGFloat = 1.5
    var color: Color = DesignToken.Colors.line

    init(_ name: Name, size: CGFloat = 16, weight: CGFloat = 1.5, color: Color = DesignToken.Colors.line) {
        self.name = name
        self.size = size
        self.weight = weight
        self.color = color
    }

    var body: some View {
        let scale = size / 24
        ZStack {
            ForEach(Array(strokes.enumerated()), id: \.offset) { _, stroke in
                stroke
                    .applying(CGAffineTransform(scaleX: scale, y: scale))
                    .stroke(color, style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
    }

    // 每个图标 = 一条（或多条拼合的）Path，全部按 24 网格手工布点
    private var strokes: [Path] { name.paths }
}

// MARK: - Path 构建

private extension Path {
    /// 零长度线 + 圆头端点 = 实心小圆点（LED、项目符）
    static func dot(_ x: CGFloat, _ y: CGFloat, r: CGFloat = 0.6) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x - r, y: y))
        p.addLine(to: CGPoint(x: x + r, y: y))
        return p
    }

    /// 手绘圆：起讫点留一道细缝并微错位，避免正圆的机械感
    static func sketchCircle(_ cx: CGFloat, _ cy: CGFloat, r: CGFloat) -> Path {
        var p = Path()
        p.addArc(
            center: CGPoint(x: cx, y: cy),
            radius: r,
            startAngle: .degrees(-68),
            endAngle: .degrees(292),
            clockwise: false
        )
        return p
    }

    static func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x1, y: y1))
        p.addLine(to: CGPoint(x: x2, y: y2))
        return p
    }
}

// MARK: - 图形目录（24×24 网格）

extension SketchIcon.Name {
    var paths: [Path] {
        switch self {
        case .plus:
            return [
                .line(12.4, 5, 11.6, 19),
                .line(5, 12.4, 19, 11.6),
            ]

        case .play:
            var tri = Path()
            tri.move(to: CGPoint(x: 9.2, y: 5.8))
            tri.addLine(to: CGPoint(x: 18.2, y: 11.8))
            tri.addLine(to: CGPoint(x: 9.4, y: 18.2))
            tri.closeSubpath()
            return [tri]

        case .pause:
            return [
                .line(9.4, 6.4, 9.5, 17.6),
                .line(14.6, 6.5, 14.5, 17.5),
            ]

        case .pencil:
            var p = Path()
            p.move(to: CGPoint(x: 4.6, y: 19.8))
            p.addLine(to: CGPoint(x: 6.1, y: 15.2))
            p.addLine(to: CGPoint(x: 16.3, y: 4.9))
            p.addLine(to: CGPoint(x: 19.4, y: 8))
            p.addLine(to: CGPoint(x: 9.2, y: 18.3))
            p.closeSubpath()
            return [
                p,
                .line(14.3, 6.9, 17.4, 9.9),
                .line(4.6, 19.8, 9.2, 18.3),
            ]

        case .trash:
            var can = Path()
            can.move(to: CGPoint(x: 7.1, y: 7.6))
            can.addLine(to: CGPoint(x: 7.6, y: 19.4))
            can.addLine(to: CGPoint(x: 16.5, y: 19.6))
            can.addLine(to: CGPoint(x: 17, y: 7.4))
            return [
                .line(5.4, 7.4, 18.6, 7.1),
                { var h = Path(); h.move(to: CGPoint(x: 9.6, y: 7.2)); h.addLine(to: CGPoint(x: 9.7, y: 4.6)); h.addLine(to: CGPoint(x: 14.3, y: 4.5)); h.addLine(to: CGPoint(x: 14.2, y: 7.2)); return h }(),
                can,
                .line(10.6, 10.6, 10.9, 16.6),
                .line(13.6, 10.6, 13.3, 16.7),
            ]

        case .bolt:
            var z = Path()
            z.move(to: CGPoint(x: 13.2, y: 3.2))
            z.addLine(to: CGPoint(x: 7, y: 13))
            z.addLine(to: CGPoint(x: 11.4, y: 13.1))
            z.addLine(to: CGPoint(x: 10.2, y: 20.8))
            z.addLine(to: CGPoint(x: 17, y: 10.4))
            z.addLine(to: CGPoint(x: 12.6, y: 10.4))
            z.closeSubpath()
            return [z]

        case .search:
            return [
                .sketchCircle(10.6, 10.4, r: 5.6),
                .line(14.7, 14.6, 19.2, 19.1),
            ]

        case .chevronDown:
            return [.line(6.2, 9.6, 12, 15.4), .line(12, 15.4, 17.8, 9.4)]

        case .chevronLeft:
            return [.line(14.4, 5.8, 8.6, 11.9), .line(8.6, 11.9, 14.3, 18.2)]

        case .arrowRight:
            return [
                .line(4.2, 12.2, 19.4, 11.8),
                .line(13.6, 6, 19.4, 11.8),
                .line(13.8, 17.7, 19.4, 11.8),
            ]

        case .check:
            return [.line(4.6, 13.2, 9.6, 17.6), .line(9.6, 17.6, 19.4, 6.6)]

        case .xmark:
            return [
                .line(6.6, 6.5, 17.4, 17.5),
                .line(17.5, 6.5, 6.5, 17.4),
            ]

        case .copy:
            var front = Path()
            front.move(to: CGPoint(x: 5.4, y: 15.2))
            front.addLine(to: CGPoint(x: 5.4, y: 4.8))
            front.addLine(to: CGPoint(x: 15.4, y: 4.6))
            front.addLine(to: CGPoint(x: 15.4, y: 8))
            var back = Path()
            back.move(to: CGPoint(x: 8.8, y: 9.4))
            back.addLine(to: CGPoint(x: 18.6, y: 9.2))
            back.addLine(to: CGPoint(x: 18.7, y: 19.4))
            back.addLine(to: CGPoint(x: 8.8, y: 19.6))
            back.closeSubpath()
            return [front, back]

        case .doc:
            var page = Path()
            page.move(to: CGPoint(x: 6.6, y: 4.2))
            page.addLine(to: CGPoint(x: 14.4, y: 4.1))
            page.addLine(to: CGPoint(x: 17.8, y: 7.6))
            page.addLine(to: CGPoint(x: 17.7, y: 19.8))
            page.addLine(to: CGPoint(x: 6.7, y: 19.9))
            page.closeSubpath()
            return [
                page,
                .line(14.4, 4.1, 14.5, 7.7),
                .line(14.5, 7.7, 17.8, 7.6),
                .line(9.4, 12.2, 15, 12),
                .line(9.4, 15.4, 15, 15.2),
            ]

        case .terminal:
            var rect = Path()
            rect.move(to: CGPoint(x: 4.2, y: 5.4))
            rect.addLine(to: CGPoint(x: 19.8, y: 5.2))
            rect.addLine(to: CGPoint(x: 19.9, y: 18.6))
            rect.addLine(to: CGPoint(x: 4.3, y: 18.8))
            rect.closeSubpath()
            var prompt = Path()
            prompt.move(to: CGPoint(x: 7.2, y: 9.8))
            prompt.addLine(to: CGPoint(x: 9.8, y: 12))
            prompt.addLine(to: CGPoint(x: 7.1, y: 14.4))
            return [
                rect,
                prompt,
                .line(12.6, 14.6, 16.2, 14.4),
            ]

        case .code:
            return [
                .line(8.6, 8, 4.6, 12),
                .line(4.6, 12, 8.5, 16),
                .line(15.4, 8, 19.4, 12),
                .line(19.4, 12, 15.5, 16),
                .line(13.1, 5.4, 10.9, 18.6),
            ]

        case .globe:
            var meridian = Path()
            meridian.move(to: CGPoint(x: 12, y: 4.2))
            meridian.addCurve(
                to: CGPoint(x: 12, y: 19.8),
                control1: CGPoint(x: 15.6, y: 8.2),
                control2: CGPoint(x: 15.6, y: 15.8)
            )
            meridian.addCurve(
                to: CGPoint(x: 12, y: 4.2),
                control1: CGPoint(x: 8.4, y: 15.8),
                control2: CGPoint(x: 8.4, y: 8.2)
            )
            return [
                .sketchCircle(12, 12, r: 7.8),
                meridian,
                .line(4.4, 11.7, 19.6, 11.5),
                .line(5.6, 15.8, 18.4, 15.7),
            ]

        case .clock:
            return [
                .sketchCircle(12, 12, r: 8),
                .line(12, 12.1, 12, 7.2),
                .line(12, 12.1, 15.4, 13.6),
                .dot(16.8, 7.4),
            ]

        case .hand:
            var palm = Path()
            palm.move(to: CGPoint(x: 9.2, y: 11.6))
            palm.addLine(to: CGPoint(x: 9.1, y: 5.2))
            palm.addArc(
                center: CGPoint(x: 11, y: 5.2),
                radius: 1.9,
                startAngle: .degrees(180),
                endAngle: .degrees(0),
                clockwise: false
            )
            palm.addLine(to: CGPoint(x: 12.9, y: 10.8))
            palm.addLine(to: CGPoint(x: 12.9, y: 4.9))
            palm.addArc(
                center: CGPoint(x: 14.7, y: 5),
                radius: 1.8,
                startAngle: .degrees(180),
                endAngle: .degrees(0),
                clockwise: false
            )
            palm.addLine(to: CGPoint(x: 16.5, y: 11.2))
            palm.addCurve(
                to: CGPoint(x: 18.2, y: 15.8),
                control1: CGPoint(x: 17.6, y: 12.6),
                control2: CGPoint(x: 18.3, y: 14.2)
            )
            palm.addCurve(
                to: CGPoint(x: 12, y: 20.2),
                control1: CGPoint(x: 18.1, y: 18.3),
                control2: CGPoint(x: 15.4, y: 20.3)
            )
            palm.addCurve(
                to: CGPoint(x: 5.8, y: 15.6),
                control1: CGPoint(x: 8.4, y: 20.1),
                control2: CGPoint(x: 5.9, y: 18.2)
            )
            palm.addCurve(
                to: CGPoint(x: 9.2, y: 11.6),
                control1: CGPoint(x: 5.7, y: 14),
                control2: CGPoint(x: 6.9, y: 11.9)
            )
            return [palm]

        case .tasks:
            var board = Path()
            board.move(to: CGPoint(x: 6.4, y: 5.2))
            board.addLine(to: CGPoint(x: 17.7, y: 5))
            board.addLine(to: CGPoint(x: 17.9, y: 19.8))
            board.addLine(to: CGPoint(x: 6.5, y: 20))
            board.closeSubpath()
            return [
                board,
                { var c = Path(); c.move(to: CGPoint(x: 9.6, y: 5.2)); c.addLine(to: CGPoint(x: 9.7, y: 3.4)); c.addLine(to: CGPoint(x: 14.3, y: 3.3)); c.addLine(to: CGPoint(x: 14.2, y: 5.1)); return c }(),
                .line(9.3, 9.6, 14.8, 9.4),
                .line(9.2, 14.6, 11.3, 16.6),
                .line(11.3, 16.6, 15.3, 11.6),
            ]

        case .sliders:
            return [
                .line(4.2, 7.5, 19.8, 7.2),
                .sketchCircle(15.4, 7.35, r: 2.1),
                .line(4.3, 12.2, 19.7, 12),
                .sketchCircle(8.6, 12.1, r: 2.1),
                .line(4.4, 16.9, 19.6, 16.7),
                .sketchCircle(12.9, 16.8, r: 2.1),
            ]

        case .server:
            var top = Path()
            top.move(to: CGPoint(x: 4.4, y: 5))
            top.addLine(to: CGPoint(x: 19.6, y: 4.8))
            top.addLine(to: CGPoint(x: 19.7, y: 10.4))
            top.addLine(to: CGPoint(x: 4.5, y: 10.6))
            top.closeSubpath()
            var bottom = Path()
            bottom.move(to: CGPoint(x: 4.5, y: 13.5))
            bottom.addLine(to: CGPoint(x: 19.7, y: 13.3))
            bottom.addLine(to: CGPoint(x: 19.6, y: 19))
            bottom.addLine(to: CGPoint(x: 4.4, y: 19.2))
            bottom.closeSubpath()
            return [
                top, bottom,
                .dot(7.6, 7.7),
                .dot(7.6, 16.2),
            ]

        case .gear:
            var p = Path()
            p.addArc(
                center: CGPoint(x: 12, y: 12.1),
                radius: 3.4,
                startAngle: .degrees(20),
                endAngle: .degrees(340),
                clockwise: false
            )
            var teeth = Path()
            for i in 0..<8 {
                let angle = Double(i) * 45.0 + 6
                let rad = angle * .pi / 180
                let inner: CGFloat = 5.1
                let outer: CGFloat = 7.4
                teeth.move(to: CGPoint(x: 12 + cos(rad) * inner, y: 12.1 + sin(rad) * inner))
                teeth.addLine(to: CGPoint(x: 12 + cos(rad) * outer, y: 12.1 + sin(rad) * outer))
            }
            return [p, teeth]

        case .pulse:
            var line = Path()
            line.move(to: CGPoint(x: 4.2, y: 12.2))
            line.addLine(to: CGPoint(x: 8.8, y: 12))
            line.addLine(to: CGPoint(x: 10.9, y: 7.4))
            line.addLine(to: CGPoint(x: 13.6, y: 16.4))
            line.addLine(to: CGPoint(x: 15.4, y: 12.1))
            line.addLine(to: CGPoint(x: 19.8, y: 11.9))
            return [line]

        case .plug:
            var body = Path()
            body.move(to: CGPoint(x: 8, y: 8.2))
            body.addLine(to: CGPoint(x: 16, y: 8))
            body.addLine(to: CGPoint(x: 15.9, y: 11.8))
            body.addCurve(
                to: CGPoint(x: 12, y: 15.4),
                control1: CGPoint(x: 15.9, y: 14),
                control2: CGPoint(x: 14.2, y: 15.4)
            )
            body.addCurve(
                to: CGPoint(x: 8.1, y: 11.8),
                control1: CGPoint(x: 9.8, y: 15.4),
                control2: CGPoint(x: 8.1, y: 14)
            )
            body.closeSubpath()
            return [
                .line(9.4, 4.3, 9.5, 8.1),
                .line(14.6, 4.2, 14.5, 8),
                body,
                .line(12, 15.4, 12, 19.8),
            ]

        case .chart:
            return [
                .line(4.4, 4.8, 4.6, 19.6),
                .line(4.6, 19.6, 19.8, 19.4),
                .line(9.2, 17.4, 9.3, 13.6),
                .line(13.1, 17.4, 13, 8.6),
                .line(17, 17.3, 17.1, 11.2),
            ]

        case .list:
            return [
                .line(8.4, 7.4, 19.6, 7.2),
                .line(8.5, 12.1, 19.5, 12),
                .line(8.6, 16.8, 19.4, 16.7),
                .dot(5.6, 7.3),
                .dot(5.7, 12),
                .dot(5.8, 16.7),
            ]

        case .bell:
            var dome = Path()
            dome.move(to: CGPoint(x: 6.4, y: 16.6))
            dome.addLine(to: CGPoint(x: 6.5, y: 10.2))
            dome.addCurve(
                to: CGPoint(x: 17.5, y: 10.2),
                control1: CGPoint(x: 6.5, y: 6.6),
                control2: CGPoint(x: 9.4, y: 4)
            )
            dome.addCurve(
                to: CGPoint(x: 17.6, y: 16.6),
                control1: CGPoint(x: 17.5, y: 4),
                control2: CGPoint(x: 17.6, y: 6.6)
            )
            return [
                dome,
                .line(4.6, 16.8, 19.4, 16.6),
                .line(9.6, 19, 9.6, 19.4),
                .line(9.6, 19.4, 12, 20.8),
                .line(12, 20.8, 14.4, 19.3),
                .line(14.4, 19.3, 14.4, 18.9),
            ]

        case .info:
            return [
                .sketchCircle(12, 12, r: 8),
                .line(12, 11, 12, 16.2),
                .dot(12, 7.8),
            ]

        case .question:
            var hook = Path()
            hook.move(to: CGPoint(x: 9.2, y: 9.4))
            hook.addCurve(
                to: CGPoint(x: 14.8, y: 9.6),
                control1: CGPoint(x: 9.2, y: 6.6),
                control2: CGPoint(x: 14.8, y: 6.4)
            )
            hook.addCurve(
                to: CGPoint(x: 12, y: 14.2),
                control1: CGPoint(x: 14.8, y: 11.6),
                control2: CGPoint(x: 12, y: 12)
            )
            return [
                .sketchCircle(12, 12, r: 8),
                hook,
                .dot(12, 17.4),
            ]

        case .warning:
            var tri = Path()
            tri.move(to: CGPoint(x: 12, y: 4.4))
            tri.addLine(to: CGPoint(x: 20.4, y: 19.2))
            tri.addLine(to: CGPoint(x: 3.6, y: 19.4))
            tri.closeSubpath()
            return [
                tri,
                .line(12, 9.6, 12, 14.2),
                .dot(12, 16.8),
            ]

        case .folder:
            var f = Path()
            f.move(to: CGPoint(x: 4.2, y: 18.6))
            f.addLine(to: CGPoint(x: 4.3, y: 6.6))
            f.addLine(to: CGPoint(x: 10, y: 6.5))
            f.addLine(to: CGPoint(x: 12, y: 8.8))
            f.addLine(to: CGPoint(x: 19.7, y: 8.7))
            f.addLine(to: CGPoint(x: 19.8, y: 18.5))
            f.closeSubpath()
            return [f]

        case .broom:
            var head = Path()
            head.move(to: CGPoint(x: 12.2, y: 10.8))
            head.addLine(to: CGPoint(x: 16.4, y: 15))
            head.addCurve(
                to: CGPoint(x: 12.4, y: 19.6),
                control1: CGPoint(x: 16.9, y: 17.2),
                control2: CGPoint(x: 15, y: 19.6)
            )
            head.addCurve(
                to: CGPoint(x: 8.2, y: 15.2),
                control1: CGPoint(x: 9.8, y: 19.6),
                control2: CGPoint(x: 8, y: 17.4)
            )
            head.closeSubpath()
            return [
                .line(19.6, 4.4, 12.2, 10.8),
                head,
                .line(6.4, 16.4, 4.4, 18.6),
                .line(8, 18.4, 6.6, 20),
            ]

        case .refresh:
            var arc = Path()
            arc.addArc(
                center: CGPoint(x: 12, y: 12.4),
                radius: 7.2,
                startAngle: .degrees(-30),
                endAngle: .degrees(245),
                clockwise: false
            )
            return [
                arc,
                .line(16.2, 3.8, 18.6, 7.4),
                .line(18.6, 7.4, 14.6, 8.2),
            ]
        }
    }
}

// MARK: - 业务模型 → 图标

extension TaskType {
    var sketchIcon: SketchIcon.Name {
        switch self {
        case .shell: return .terminal
        case .python: return .code
        case .http: return .globe
        }
    }
}

extension TriggerType {
    var sketchIcon: SketchIcon.Name {
        switch self {
        case .manual: return .hand
        case .cron: return .clock
        }
    }
}

extension TaskSchedulerViewModel.SidebarItem {
    var sketchIcon: SketchIcon.Name {
        switch self {
        case .tasks: return .tasks
        case .executions: return .clock
        case .settings: return .sliders
        case .mcpStatus: return .server
        }
    }
}
