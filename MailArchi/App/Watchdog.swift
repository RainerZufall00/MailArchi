#if DEBUG
import Foundation

/// Notes when the main thread doesn't answer. Only for one measurement, comes out again.
nonisolated enum Watchdog {
    static func start() {
        note("start")
        Thread.detachNewThread {
            while true {
                let begin = Date.now
                let answer = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { answer.signal() }
                if answer.wait(timeout: .now() + 1.5) == .timedOut {
                    try? "\(ProcessInfo.processInfo.processIdentifier)".write(toFile: "/tmp/mailarchi-hang", atomically: false, encoding: .utf8)
                    answer.wait()
                    note("stalled \(Date.now.timeIntervalSince(begin))")
                }
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
    }

    static func note(_ text: String) {
        guard let file = fopen("/tmp/mailarchi.log", "a") else { return }
        fputs("\(Date.now.ISO8601Format()) \(ProcessInfo.processInfo.processIdentifier) \(text)\n", file)
        fclose(file)
    }
}
#endif
