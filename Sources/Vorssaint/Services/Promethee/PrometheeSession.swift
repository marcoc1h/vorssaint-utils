// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// What the island shows of a Promethee focus session.
enum PrometheeSessionState: Equatable {
    case noSession
    case running(elapsed: TimeInterval, title: String?)
    case paused(elapsed: TimeInterval, title: String?)
}

/// The live session as Promethee saves it, in milliseconds since 1970.
/// Promethee adds a pause to `totalPause` only once it ends; until then
/// `pauseStarted` holds when it began.
struct PrometheeSession: Equatable {
    var title: String?
    var started: Int64
    var pauseStarted: Int64?
    var totalPause: Int64
    var resumedGap: Int64

    func state(at now: Date) -> PrometheeSessionState {
        let end = pauseStarted.map(Double.init) ?? now.timeIntervalSince1970 * 1000
        let elapsed = max(0, (end - Double(started) - Double(totalPause) - Double(resumedGap)) / 1000)
        return pauseStarted == nil ? .running(elapsed: elapsed, title: title) : .paused(elapsed: elapsed, title: title)
    }
}
