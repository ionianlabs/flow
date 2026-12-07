import Foundation

/// One line per cleanup that reached the guards, in `~/Library/Logs/Ionian Flow/cleanup.log`:
/// `2026-05-01T09:30:00+02:00 rejected (changed wording) 14` (time, outcome, input length in words).
/// Never any dictated text, model output, vocabulary or app name. Writes go through one background queue, so the
/// paste path does not wait for the disk; a failed write is dropped silently.
struct CleanupLog: Sendable {
    /// nil: log nothing.
    let url: URL?
    /// Past this size the oldest half is dropped.
    var maxBytes = 1_000_000

    private static let queue = DispatchQueue(label: "ionian.flow.cleanup-log", qos: .utility)

    /// The real log; under `IONIAN_FLOW_TEST_DIR` it sits in that folder, so a test run never touches the real one.
    static var standard: CleanupLog {
        if let dir = Settings.testDir { return CleanupLog(url: dir.appendingPathComponent("cleanup.log")) }
        return CleanupLog(url: URL(fileURLWithPath: NSHomeDirectory() + "/Library/Logs/Ionian Flow/cleanup.log"))
    }

    /// `outcome` is `accepted`, `unchanged` or `rejected (<reason>)`.
    func record(_ outcome: String, words: Int, at date: Date = Date()) {
        guard let url else { return }
        let stamp = ISO8601DateFormatter()
        stamp.timeZone = .current
        let line = "\(stamp.string(from: date)) \(outcome) \(words)\n"
        let limit = maxBytes
        Self.queue.async { Self.append(line, to: url, limit: limit) }
    }

    /// Waits until the lines recorded so far are written (tests).
    func flush() { Self.queue.sync {} }

    private static func append(_ line: String, to url: URL, limit: Int) {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? Int ?? 0
        if size > limit, let data = try? Data(contentsOf: url) {  // keep the newest half, from a line start
            var tail = data.suffix(data.count / 2)
            if let nl = tail.firstIndex(of: 10) { tail = tail.suffix(from: tail.index(after: nl)) }
            try? Data(tail).write(to: url, options: .atomic)
        }
        if !fm.fileExists(atPath: url.path) { fm.createFile(atPath: url.path, contents: nil) }
        guard let h = try? FileHandle(forWritingTo: url) else { return }
        defer { try? h.close() }
        _ = try? h.seekToEnd()
        try? h.write(contentsOf: Data(line.utf8))
    }
}
