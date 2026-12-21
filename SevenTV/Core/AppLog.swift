import Foundation

/// 运行日志（我的页可查看/复制，方便真机回传定位）。
final class AppLog: ObservableObject {
    static let shared = AppLog()
    @Published private(set) var lines: [String] = []

    private let fmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    func log(_ message: String) {
        let line = "[\(fmt.string(from: Date()))] \(message)"
        DispatchQueue.main.async {
            self.lines.append(line)
            if self.lines.count > 500 { self.lines.removeFirst(self.lines.count - 500) }
        }
    }

    var text: String { lines.joined(separator: "\n") }

    func clear() { lines.removeAll() }
}
