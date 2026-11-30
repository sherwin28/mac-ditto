import Foundation

/// A simple local command channel over a Unix domain socket.
///
/// Ditto can be driven from the command line; this gives the macOS build the
/// same ability and makes the app scriptable and testable.
final class CommandChannel {

    /// Where status output is written for callers to read back.
    static var statusPath: String {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("macditto-status.txt").path
    }

    var onCommand: ((String) -> Void)?

    private let path: String
    private var listener: FileHandle?
    private var source: DispatchSourceRead?

    init(path: String) {
        self.path = path
    }

    func start() {
        try? FileManager.default.removeItem(atPath: path)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = Array(path.utf8)
        guard pathBytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { return }
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            raw.copyBytes(from: pathBytes)
        }

        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, size)
            }
        }
        guard bindResult == 0 else { close(fd); return }

        listen(fd, 8)

        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
        listener = handle

        let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        src.setEventHandler { [weak self] in
            self?.acceptConnection()
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    private func acceptConnection() {
        let clientFD = accept(listener?.fileDescriptor ?? -1, nil, nil)
        guard clientFD >= 0 else { return }

        // Read the command (a single line).
        var buffer = [UInt8](repeating: 0, count: 1024)
        let count = read(clientFD, &buffer, buffer.count)
        guard count > 0 else { close(clientFD); return }

        let raw = buffer[0..<count]
        let text = String(decoding: raw, as: UTF8.self)
        let command = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\0", with: "")

        if !command.isEmpty {
            onCommand?(command)
        }
        close(clientFD)
    }

    deinit {
        source?.cancel()
        if let fd = listener?.fileDescriptor { close(fd) }
        try? FileManager.default.removeItem(atPath: path)
    }
}

/// Sends a command to a running MacDitto instance.
///
/// Usage: `macditto-ctl popup`
enum CommandClient {
    static var socketPath: String {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("macditto.sock").path
    }

    @discardableResult
    static func send(_ command: String) -> Bool {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = Array(socketPath.utf8)
        guard pathBytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { return false }
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            raw.copyBytes(from: pathBytes)
        }

        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let result = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, size)
            }
        }
        guard result == 0 else { return false }

        _ = command.withCString { ptr in
            write(fd, ptr, strlen(ptr))
        }
        return true
    }
}
