#if DEBUG
import Foundation

/// Debug builds only. One line per AI request (sent or stopped) and per analytics event, printed
/// and, with `-debugEventLog /path/to/file`, appended to that file so a UI test can read it.
enum DebugEventLog {
    private static let queue = DispatchQueue(label: "DebugEventLog")

    static func record(_ line: String) {
        print(line)
        guard let path = UserDefaults.standard.string(forKey: "debugEventLog") else { return }
        queue.sync {
            let data = Data((line + "\n").utf8)
            if let handle = FileHandle(forWritingAtPath: path) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            } else {
                FileManager.default.createFile(atPath: path, contents: data)
            }
        }
    }
}
#endif
