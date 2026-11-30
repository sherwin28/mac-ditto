// Lists the on-screen windows of an application, so a screenshot can be
// taken of a specific one.
//
// Usage: swift list_windows.swift <bundle-id-substring>
import CoreGraphics
import Foundation

let needle = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "MacDitto"

let options = CGWindowListOption(arrayLiteral: .optionOnScreenOnly, .excludeDesktopElements)
guard let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
    exit(1)
}

for window in info {
    guard let owner = window[kCGWindowOwnerName as String] as? String else { continue }
    guard owner.lowercased().contains(needle.lowercased()) else { continue }
    let number = window[kCGWindowNumber as String] as? Int ?? 0
    let name = window[kCGWindowName as String] as? String ?? ""
    let bounds = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
    let layer = window[kCGWindowLayer as String] as? Int ?? 0
    print("id=\(number) owner=\(owner) name=\(name) layer=\(layer) bounds=\(bounds)")
}
