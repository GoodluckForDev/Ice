import CoreGraphics
import Testing
@testable import IceMacOS27Core

/// The bar this was measured on, 2026-12-24 on macOS 27.2.1: Stats' items stand among the
/// system ones.
@Suite("System item frames")
struct SystemItemFrames27Tests {
    private func entry(_ x: CGFloat, _ width: CGFloat, isButton: Bool) -> ClockBridgeZone27.Entry {
        .init(frame: CGRect(x: x, y: 4, width: width, height: 24), isButton: isButton)
    }

    private var bar: [ClockBridgeZone27.Entry] {
        [
            entry(989, 18, isButton: true), entry(1043, 33, isButton: true),
            entry(1138, 22, isButton: false), entry(1175, 57, isButton: true),
            entry(1247, 26, isButton: false), entry(1288, 33, isButton: true),
            entry(1336, 26, isButton: false), entry(1378, 114, isButton: false),
        ]
    }

    private func bridges(_ x: CGFloat) -> Bool {
        ClockBridgeZone27.shouldBridge(
            click: CGPoint(x: x, y: 15),
            systemItemFrames: ClockBridgeZone27.systemItemFrames(entries: bar, span: 130),
            isConcealing: true
        )
    }

    @Test("A click on an application's item is left alone wherever it stands", arguments: [998, 1060, 1200, 1300] as [CGFloat])
    func applicationItems(x: CGFloat) {
        #expect(!bridges(x))
    }

    @Test("A click on any system item is bridged", arguments: [1149, 1260, 1349, 1430] as [CGFloat])
    func systemItems(x: CGFloat) {
        #expect(bridges(x))
    }

    @Test("A bar that lists only buttons falls back to the span")
    func fallback() {
        let frames = ClockBridgeZone27.systemItemFrames(
            entries: [entry(1000, 33, isButton: true), entry(1336, 26, isButton: true), entry(1378, 114, isButton: true)],
            span: 130
        )
        #expect(frames.map(\.minX) == [1336, 1378])
    }

    @Test("Entries without geometry are not system items")
    func withoutGeometry() {
        #expect(ClockBridgeZone27.systemItemFrames(entries: [.init(frame: .zero, isButton: false)], span: 130).isEmpty)
    }
}
