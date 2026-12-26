//
//  RememberedItemStore27.swift
//  Ice
//

import Cocoa
import OSLog

/// What Ice knows of the items of applications it cannot see.
///
/// A concealed application publishes no `AXExtrasMenuBar` at all on macOS 27, so the only
/// account of its items is what Ice saw while they were on the bar — and, across a launch,
/// what it wrote down last time. See ``RememberedItem27``.
@available(macOS 27.0, *)
@MainActor
final class RememberedItemStore27 {
    private static let logger = Logger(category: "RememberedItemStore27")

    /// The items of the applications that are running.
    private(set) var itemsByBundleID = [String: [MenuBarItem]]()

    /// The items of the applications that are not running, kept for when they come back.
    ///
    /// They used to be dropped, on the understanding that Ice would read them again. Beside a
    /// notch it cannot: macOS folds what does not fit behind its "«", and a folded item is not
    /// published either, hidden by Ice or not. So every hidden application that was restarted
    /// went missing from the Ice Bar and stayed missing — Claude, Lark and ChatGPT, measured
    /// 2026-12-24 on macOS 27.2.1.
    private var dormant = [String: [RememberedItem27]]()

    /// What was last written, so the bar's constant small movements do not write on every read.
    private var savedSignature: String?

    /// Reads back what was remembered, for the applications that are running now.
    ///
    /// One that is not running is set aside until it is, like one that stops while Ice runs.
    func load() {
        guard let stored = Defaults.dictionary(forKey: .macOS27RememberedItems) else {
            return
        }
        let decoded = RememberedItems27.decode(anyStored: stored)
        if decoded.count < stored.count {
            Self.logger.notice(
                "Dropped \(stored.count - decoded.count, privacy: .public) of \(stored.count, privacy: .public) remembered applications: their records could not be read back"
            )
        }
        itemsByBundleID.removeAll()
        dormant = decoded
        settleOwners()
        Self.logger.notice(
            "Remembered \(self.itemsByBundleID.count, privacy: .public) applications' items from the last run, and \(self.dormant.count, privacy: .public) that are not running"
        )
    }

    /// Takes in what a read of the bar reported, and writes the set down if it changed.
    func remember(_ items: [MenuBarItem]) {
        var reported = [String: [MenuBarItem]]()
        for item in items where !item.isControlItem && !item.isSystemClone && item.canBeHidden {
            guard let bundleID = item.sourceApplication?.bundleIdentifier else {
                continue
            }
            reported[bundleID, default: []].append(item)
        }
        itemsByBundleID.merge(reported) { _, new in new }
        for bundleID in reported.keys {
            dormant[bundleID] = nil
        }
        settleOwners()
        save()
    }

    /// Hands the items of a restarted application to its new process, and sets aside those of
    /// one that is not running.
    func settleOwners() {
        var running = [String: [pid_t]]()
        for application in NSWorkspace.shared.runningApplications {
            if let bundleID = application.bundleIdentifier {
                running[bundleID, default: []].append(application.processIdentifier)
            }
        }
        for (bundleID, items) in itemsByBundleID {
            let pids = running[bundleID] ?? []
            if !items.allSatisfy({ pids.contains($0.ownerPID) }) {
                itemsByBundleID[bundleID] = nil
                dormant[bundleID] = Self.records(of: items)
            }
        }
        for (bundleID, records) in dormant {
            guard let pid = RememberedItems27.owner(remembered: [], running: running[bundleID] ?? []) else {
                continue
            }
            dormant[bundleID] = nil
            itemsByBundleID[bundleID] = records.map { record in
                MenuBarItem(
                    tag: MenuBarItemTag(namespace: .string(bundleID), title: record.tag),
                    syntheticWindowID: record.windowID,
                    ownerPID: pid,
                    bounds: record.bounds,
                    title: record.title,
                    isOnScreen: false
                )
            }
        }
    }

    private static func records(of items: [MenuBarItem]) -> [RememberedItem27] {
        items.map { item in
            RememberedItem27(tag: item.tag.title, windowID: item.windowID, bounds: item.bounds, title: item.title)
        }
    }

    /// Whether every one of the given applications has items Ice knows of.
    func knowsEveryItem(of bundleIDs: some Collection<String>) -> Bool {
        bundleIDs.allSatisfy { itemsByBundleID[$0] != nil }
    }

    /// The remembered items of the given concealed applications that a read has no account of.
    func items(ofConcealed bundleIDs: Set<String>, missingFrom reported: [MenuBarItem]) -> [MenuBarItem] {
        let seen = Set(reported.compactMap { $0.sourceApplication?.bundleIdentifier })
        return itemsByBundleID
            .filter { bundleID, _ in bundleIDs.contains(bundleID) && !seen.contains(bundleID) }
            .flatMap(\.value)
    }

    private func save() {
        let records = dormant.merging(itemsByBundleID.mapValues(Self.records)) { _, live in live }
        let signature = RememberedItems27.signature(of: records)
        guard signature != savedSignature else {
            return
        }
        savedSignature = signature
        Defaults.set(RememberedItems27.encode(records), forKey: .macOS27RememberedItems)
    }
}
