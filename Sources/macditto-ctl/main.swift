import Foundation

/// `macditto-ctl` — a small command line client for a running MacDitto instance.
///
/// Usage:
///   macditto-ctl popup      open the clipboard history popup
///   macditto-ctl hide       close the popup
///   macditto-ctl toggle     toggle the popup
///   macditto-ctl main       open the main history window
///   macditto-ctl status     print the current status
///   macditto-ctl loginitem  print the login item state (add "on"/"off" to change it)
///   macditto-ctl quit       quit MacDitto

// Everything after the program name is the command, so arguments such as
// "newgroup Work" arrive intact.
let command = CommandLine.arguments.count > 1
    ? CommandLine.arguments.dropFirst().joined(separator: " ")
    : "status"

// Send the command over the local socket.
let socketPath = FileManager.default.temporaryDirectory
    .appendingPathComponent("macditto.sock").path

let fd = socket(AF_UNIX, SOCK_STREAM, 0)
guard fd >= 0 else {
    FileHandle.standardError.write(Data("macditto-ctl: cannot create socket\n".utf8))
    exit(1)
}
defer { close(fd) }

var addr = sockaddr_un()
addr.sun_family = sa_family_t(AF_UNIX)
let pathBytes = Array(socketPath.utf8)
guard pathBytes.count < MemoryLayout.size(ofValue: addr.sun_path) else {
    FileHandle.standardError.write(Data("macditto-ctl: socket path too long\n".utf8))
    exit(1)
}
withUnsafeMutableBytes(of: &addr.sun_path) { raw in
    raw.copyBytes(from: pathBytes)
}

let size = socklen_t(MemoryLayout<sockaddr_un>.size)
let connected = withUnsafePointer(to: &addr) { ptr in
    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        connect(fd, $0, size)
    }
}

guard connected == 0 else {
    FileHandle.standardError.write(
        Data("macditto-ctl: MacDitto is not running\n".utf8)
    )
    exit(1)
}

_ = command.withCString { ptr in
    write(fd, ptr, strlen(ptr))
}
close(fd)

if command == "status" || command.hasPrefix("loginitem") {
    // Give the app a moment to write its status file.
    Thread.sleep(forTimeInterval: 0.4)
    let statusPath = FileManager.default.temporaryDirectory
        .appendingPathComponent("macditto-status.txt").path
    if let contents = try? String(contentsOfFile: statusPath, encoding: .utf8) {
        print(contents)
    }
}
