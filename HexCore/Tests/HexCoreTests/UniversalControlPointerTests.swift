import CoreGraphics
import Dependencies
import Foundation
@testable import HexCore
import Testing

struct UniversalControlPointerTests {
    // Osa's single built-in display, as probed on 2026-12-16.
    let laptop = CGRect(x: 0, y: 0, width: 3200, height: 1800)

    func pointer(
        running: Bool = true,
        visible: Bool? = false,
        at location: CGPoint,
        displays: [CGRect]? = nil
    ) -> UniversalControlPointer {
        UniversalControlPointer(
            universalControlRunning: running,
            cursorVisible: visible,
            location: location,
            displays: displays ?? [laptop]
        )
    }

    @Test
    func awayWhenHiddenAndParkedOnTheEdgeItLeftThrough() {
        // Probed while the pointer was on Ardilla: hidden, parked at x=0.
        #expect(pointer(at: CGPoint(x: 0, y: 811)).isAway)
    }

    @Test
    func awayOnEveryOuterEdge() {
        #expect(pointer(at: CGPoint(x: 3199, y: 900)).isAway)
        #expect(pointer(at: CGPoint(x: 1600, y: 0)).isAway)
        #expect(pointer(at: CGPoint(x: 1600, y: 1799)).isAway)
        #expect(pointer(at: CGPoint(x: 3199.6, y: 900)).isAway)
    }

    @Test
    func hereWhenTheCursorIsVisibleEvenOnTheEdge() {
        #expect(!pointer(visible: true, at: CGPoint(x: 0, y: 811)).isAway)
    }

    @Test
    func hereWhenHiddenAwayFromAnyEdge() {
        // An app hiding the cursor mid-screen, or a probe reading it as hidden there.
        #expect(!pointer(at: CGPoint(x: 1377, y: 1146)).isAway)
        // Left near the edge by hand: probed at x=8.
        #expect(!pointer(at: CGPoint(x: 8, y: 1149)).isAway)
    }

    @Test
    func hereWhenUniversalControlIsNotRunning() {
        #expect(!pointer(running: false, at: CGPoint(x: 0, y: 811)).isAway)
    }

    @Test
    func hereWhenVisibilityCannotBeRead() {
        #expect(!pointer(visible: nil, at: CGPoint(x: 0, y: 811)).isAway)
    }

    @Test
    func anEdgeSharedWithAnotherDisplayIsNotOuter() {
        let external = CGRect(x: 3200, y: 0, width: 2560, height: 1440)
        let displays = [laptop, external]
        #expect(!pointer(at: CGPoint(x: 3199, y: 700), displays: displays).isAway)
        #expect(!pointer(at: CGPoint(x: 3200, y: 700), displays: displays).isAway)
        // Below the external display's bottom, the laptop's right edge is outer again.
        #expect(pointer(at: CGPoint(x: 3199, y: 1600), displays: displays).isAway)
        #expect(pointer(at: CGPoint(x: 5759, y: 700), displays: displays).isAway)
    }

    @Test
    func ignoredPressProducesNothingUntilReleasedThenWorksAgain() {
        var processor = withDependencies {
            $0.date.now = Date(timeIntervalSince1970: 0)
        } operation: {
            HotKeyProcessor(hotkey: HotKey(key: nil, modifiers: [.option]))
        }

        func send(_ modifiers: Modifiers, at time: TimeInterval) -> HotKeyProcessor.Output? {
            withDependencies {
                $0.date.now = Date(timeIntervalSince1970: time)
            } operation: {
                processor.process(keyEvent: KeyEvent(key: nil, modifiers: modifiers))
            }
        }

        #expect(send([.option], at: 0) == .startRecording)
        processor.ignoreCurrentPress()
        #expect(processor.state == .idle)
        #expect(send([.option], at: 0.5) == nil)
        #expect(send([], at: 1.0) == nil)
        #expect(processor.state == .idle)

        // The next press, with the pointer back, starts normally.
        #expect(send([.option], at: 5.0) == .startRecording)
        #expect(send([], at: 6.0) == .stopRecording)
    }
}
