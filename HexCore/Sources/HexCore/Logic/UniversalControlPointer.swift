import CoreGraphics

/// Decides whether this Mac's pointer is away on another Mac through Universal Control.
///
/// With Universal Control, the Mac the keyboard is attached to still sees every
/// modifier press at its own event taps, even while the pointer (and the keys)
/// belong to the other Mac. Probing on macOS 27 found nothing in the key event
/// itself that tells the two apart: same source, same keyboard type, at both the
/// HID and the annotated-session tap. What does differ is the pointer: while it
/// is away, macOS hides this Mac's cursor and parks it on the screen edge it left
/// through. A cursor an app hides while you type stays reported as visible, and a
/// cursor you leave near an edge stays visible, so requiring both conditions keeps
/// local presses working.
///
/// The receiving Mac needs no rule: it sees the forwarded press and starts normally.
public struct UniversalControlPointer: Equatable, Sendable {
    /// Whether the Universal Control process is running on this Mac.
    public var universalControlRunning: Bool
    /// Whether the system reports the cursor as visible; nil when that can't be read.
    public var cursorVisible: Bool?
    /// The cursor position in global display coordinates (origin top-left, as CGEvent reports it).
    public var location: CGPoint
    /// The bounds of every active display, in the same coordinates.
    public var displays: [CGRect]

    public init(universalControlRunning: Bool, cursorVisible: Bool?, location: CGPoint, displays: [CGRect]) {
        self.universalControlRunning = universalControlRunning
        self.cursorVisible = cursorVisible
        self.location = location
        self.displays = displays
    }

    /// True when the pointer is on another Mac, so this Mac should ignore the hotkey.
    /// Unknown visibility counts as here, so Hex never goes deaf on a system where the
    /// check isn't available.
    public var isAway: Bool {
        universalControlRunning && cursorVisible == false && isOnOuterEdge
    }

    /// Whether the location sits on the edge of a display with no other display beyond it.
    var isOnOuterEdge: Bool {
        let tolerance: CGFloat = 1
        for display in displays {
            let x = location.x, y = location.y
            let withinY = y >= display.minY - tolerance && y <= display.maxY + tolerance
            let withinX = x >= display.minX - tolerance && x <= display.maxX + tolerance
            let candidates: [(Bool, CGPoint)] = [
                (withinY && abs(x - display.minX) <= tolerance, CGPoint(x: display.minX - 2, y: y)),
                (withinY && abs(x - (display.maxX - 1)) <= tolerance, CGPoint(x: display.maxX + 1, y: y)),
                (withinX && abs(y - display.minY) <= tolerance, CGPoint(x: x, y: display.minY - 2)),
                (withinX && abs(y - (display.maxY - 1)) <= tolerance, CGPoint(x: x, y: display.maxY + 1)),
            ]
            for (onEdge, beyond) in candidates where onEdge {
                if !displays.contains(where: { $0.contains(beyond) }) {
                    return true
                }
            }
        }
        return false
    }
}
