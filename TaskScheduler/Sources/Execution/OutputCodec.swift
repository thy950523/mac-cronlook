import Foundation

/// 执行输出统一解码：UTF-8 容错解码 + 超限截断（脚本输出与 HTTP 响应体共用）
enum OutputCodec {
    /// 写入执行记录的单字段最大字节数，超出截断（防止失控输出撑爆内存/数据库）
    static let maxBytes = 1024 * 1024

    static func decode(_ data: Data) -> String {
        guard data.count > maxBytes else {
            return String(decoding: data, as: UTF8.self)
        }
        return String(decoding: data.prefix(maxBytes), as: UTF8.self)
            + "\n...[输出超过 \(maxBytes) 字节，已截断]"
    }
}
