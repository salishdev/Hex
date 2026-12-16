import AppKit
import CoreGraphics
import Dependencies
import DependenciesMacros
import Foundation
import HexCore

/// Reads whether this Mac's pointer is away on another Mac through Universal Control.
/// The rule lives in `UniversalControlPointer`; this client only gathers the live values.
@DependencyClient
struct UniversalControlClient {
  var pointer: @Sendable () -> UniversalControlPointer = {
    UniversalControlPointer(universalControlRunning: false, cursorVisible: nil, location: .zero, displays: [])
  }
}

extension UniversalControlClient: DependencyKey {
  static var liveValue: Self {
    .init(pointer: {
      UniversalControlPointer(
        universalControlRunning: !NSRunningApplication
          .runningApplications(withBundleIdentifier: "com.apple.universalcontrol").isEmpty,
        cursorVisible: cursorIsVisible(),
        location: CGEvent(source: nil)?.location ?? .zero,
        displays: activeDisplayBounds()
      )
    })
  }

  static var testValue: Self {
    .init(pointer: {
      UniversalControlPointer(universalControlRunning: false, cursorVisible: true, location: .zero, displays: [])
    })
  }
}

extension DependencyValues {
  var universalControl: UniversalControlClient {
    get { self[UniversalControlClient.self] }
    set { self[UniversalControlClient.self] = newValue }
  }
}

/// `CGCursorIsVisible` is marked unavailable in the SDK but still exported by CoreGraphics,
/// and it is the one signal that tells a pointer away through Universal Control from one
/// left on the edge by hand. Looked up at runtime so a macOS that drops it gives nil,
/// which the rule treats as "here".
private typealias CursorIsVisibleFunction = @convention(c) () -> Bool

private let cursorIsVisibleFunction: CursorIsVisibleFunction? = {
  guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGCursorIsVisible") else {
    HexLog.hotKey.notice("CGCursorIsVisible unavailable; Universal Control hotkey check disabled")
    return nil
  }
  return unsafeBitCast(symbol, to: CursorIsVisibleFunction.self)
}()

private func cursorIsVisible() -> Bool? {
  cursorIsVisibleFunction?()
}

private func activeDisplayBounds() -> [CGRect] {
  var count: UInt32 = 0
  guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
  var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
  guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
  return ids.prefix(Int(count)).map(CGDisplayBounds)
}
