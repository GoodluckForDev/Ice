//
//  ClockBridgeZone27.swift
//  Ice
//

import CoreGraphics

/// Decides whether a click must be let through to a system item.
///
/// While an assessment-mode assertion is live, MenuBarAgent ignores clicks on
/// the clock (measured on macOS 27.0), so such clicks lift the assertion first.
enum ClockBridgeZone27 {
    static func shouldBridge(click: CGPoint, systemItemFrames: [CGRect], isConcealing: Bool) -> Bool {
        guard isConcealing else {
            return false
        }
        return systemItemFrames.contains { $0.insetBy(dx: -1, dy: -1).contains(click) }
    }

    /// One entry of a bar's window, as MenuBarAgent lists it.
    struct Entry {
        let frame: CGRect
        /// MenuBarAgent lists an application's item as a button and a system item as a group.
        let isButton: Bool
    }

    /// The frames of the system items among a bar's entries.
    ///
    /// They were told by their place: whatever stood within a span of the clock. macOS 27 mixes
    /// applications' items in among them, so an item of Stats between the battery and Control
    /// Centre was taken for a system one. A click on it lifted concealment, opened its popover
    /// and hid the bar again 50 ms later, which closed it, while Wi-Fi stood outside the span
    /// and was not helped at all (measured 2026-12-24 on macOS 27.2.1). The span is kept for a
    /// bar that lists no groups.
    static func systemItemFrames(entries: [Entry], span: CGFloat) -> [CGRect] {
        let drawn = entries.filter { $0.frame.width > 1 }
        let groups = drawn.filter { !$0.isButton }
        guard groups.isEmpty else {
            return groups.map(\.frame)
        }
        guard let clock = drawn.map(\.frame).max(by: { $0.width < $1.width }) else {
            return []
        }
        return drawn.map(\.frame).filter { $0.minX >= clock.minX - span }
    }
}
