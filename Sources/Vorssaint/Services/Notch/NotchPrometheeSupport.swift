// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// The focus session running in Promethee as a live activity of the closed
/// island, for those who turn it on.
enum NotchPrometheeSupport {
    /// What the strip shows of a session: its clock, and whether it runs.
    struct Reading: Equatable {
        var elapsed: TimeInterval
        var paused: Bool

        /// Nil without a session, when the island shows nothing of Promethee.
        init?(_ state: PrometheeSessionState) {
            switch state {
            case .noSession: return nil
            case .running(let elapsed, _): self.init(elapsed: elapsed, paused: false)
            case .paused(let elapsed, _): self.init(elapsed: elapsed, paused: true)
            }
        }

        init(elapsed: TimeInterval, paused: Bool) {
            self.elapsed = elapsed
            self.paused = paused
        }
    }

    static let logoSide: CGFloat = 14
    /// Between the logo and the state beside it.
    static let markSpacing: CGFloat = 5
    static let runningSide: CGFloat = 8
    static let pausedSide: CGFloat = 9
    /// Between the strip's shoulder and the logo.
    static let logoInset: CGFloat = 12
    /// Between the clock and the strip's end.
    static let clockInset: CGFloat = 14
    /// The wings of a clock under an hour; a longer one widens them.
    static let wing: CGFloat = 56
    static let pausedOpacity = 0.5

    static let stateFade: TimeInterval = 0.2
    static let arrivalFade: TimeInterval = 0.2

    /// The strip waits for the wings to make room. With reduced motion they
    /// are there at once, and only the fade is left.
    static func arrivalDelay(reduceMotion: Bool) -> TimeInterval { reduceMotion ? 0 : 0.1 }

    /// The strip fades out before the wings fold.
    static func departureFade(reduceMotion: Bool) -> TimeInterval { reduceMotion ? 0.2 : 0.16 }

    /// The logo's distance from the strip's end. A wing short of room gives
    /// up some of it before the session's state would slip under the camera.
    static func leadingInset(in geometry: NotchGeometry) -> CGFloat {
        let mark = logoSide + markSpacing + pausedSide
        return max(0, min(geometry.compactActivityShoulder + logoInset, geometry.compactActivityWingWidth - mark))
    }

    static func showsActivity(in defaults: UserDefaults = .standard) -> Bool {
        NotchSupport.isEnabled(in: defaults) && defaults.bool(forKey: DefaultsKey.notchPrometheeActivity)
    }

    /// Whole seconds passed: "4:05" under an hour, then "1:04:05".
    static func clockText(_ elapsed: TimeInterval) -> String {
        let total = elapsed.isFinite ? Int(min(Double(Int32.max), max(0, elapsed))) : 0
        let (hours, minutes, seconds) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%d:%02d", minutes, seconds)
    }

    static func textSize(height: CGFloat) -> CGFloat { min(13, height - 6) }

    /// Wide enough for the clock, which past an hour outgrows the usual wing.
    static func stripWing(elapsed: TimeInterval, in geometry: NotchGeometry) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: textSize(height: geometry.stripHeight), weight: .medium)
        let clock = (NotchAgentSupport.readingShape(clockText(elapsed)) as NSString)
            .size(withAttributes: [.font: font]).width.rounded(.up)
        return max(wing, clock + clockInset + NotchAgentSupport.stripCameraGap)
    }
}
