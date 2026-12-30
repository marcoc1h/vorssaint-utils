// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The closed island's Promethee strip: its clock, its switch, and how the
/// island takes it in and lets it go.
enum PrometheeStripTests {
    static func run(_ suite: TestSuite) {
        clock(suite)
        gate(suite)
        order(suite)
        transitions(suite)
        for language in AppLanguage.allCases {
            let text = FeatureStrings.notchPromethee(language)
            suite.expect(text.activity.contains("Promethee") && text.activityHint.contains("Promethee")
                         && !text.running.isEmpty && !text.paused.isEmpty && text.running != text.paused,
                         "the strip has its words in \(language.rawValue)")
        }
    }

    private static func clock(_ suite: TestSuite) {
        typealias Support = VorssaintTests.NotchPrometheeSupport
        for (elapsed, text) in [(0, "0:00"), (0.99, "0:00"), (9, "0:09"), (65, "1:05"), (1458, "24:18"),
                                (3599.9, "59:59"), (3600, "1:00:00"), (3661, "1:01:01"), (36_000, "10:00:00"),
                                (-5, "0:00"), (.nan, "0:00"), (.infinity, "0:00")] as [(TimeInterval, String)] {
            suite.expect(Support.clockText(elapsed) == text, "\(elapsed) seconds read \(text)")
        }
        suite.expect(Support.Reading(.noSession) == nil, "no session has nothing to show")
        suite.expect(Support.Reading(.running(elapsed: 5, title: "x")) == .init(elapsed: 5, paused: false)
                     && Support.Reading(.paused(elapsed: 5, title: nil)) == .init(elapsed: 5, paused: true),
                     "a session shows its clock and whether it is paused")
        suite.expect(Support.arrivalDelay(reduceMotion: true) == 0 && Support.departureFade(reduceMotion: true) == 0.2
                     && Support.arrivalDelay(reduceMotion: false) == 0.1 && Support.departureFade(reduceMotion: false) == 0.16,
                     "reduced motion keeps plain fades")
        for (room, inset) in [(200, 18.08), (44, 16)] as [(CGFloat, CGFloat)] {
            let strip = NotchGeometry(screen: CGRect(x: 0, y: 0, width: 1470, height: 956), safeAreaTop: 32,
                                      cameraWidth: 185, menuBarHeight: 32, compactSideRoom: room)
                .compactAgentGeometry(wing: Support.wing)
            suite.expectClose(Double(Support.leadingInset(in: strip)), Double(inset),
                              "the logo sits 12 points past the shoulder, or closer in a short wing", tol: 0.01)
        }
    }

    private static func gate(_ suite: TestSuite) {
        typealias Support = VorssaintTests.NotchPrometheeSupport
        let domain = "com.vorssaint.tests.notch-promethee"
        let defaults = UserDefaults(suiteName: domain)!
        defaults.removePersistentDomain(forName: domain)
        defer { defaults.removePersistentDomain(forName: domain) }
        for (key, value) in Defaults.registeredDefaults where key.hasPrefix("notch") { defaults.set(value, forKey: key) }
        for (key, value) in AppFeature.availabilityDefaults { defaults.set(value, forKey: key) }
        defaults.set(true, forKey: DefaultsKey.notchEnabled)
        suite.expect(!Support.showsActivity(in: defaults), "Promethee stays out of the island until it is turned on")
        defaults.set(true, forKey: DefaultsKey.notchPrometheeActivity)
        suite.expect(Support.showsActivity(in: defaults), "the strip follows its switch")
        defaults.set(false, forKey: DefaultsKey.notchEnabled)
        suite.expect(!Support.showsActivity(in: defaults), "the island's master switch gates it too")
        suite.expect(SettingsBackupSupport.exportKeys().contains(DefaultsKey.notchPrometheeActivity),
                     "the switch travels in settings backup")
    }

    private static func order(_ suite: TestSuite) {
        suite.expect(NotchSupport.compactActivities(timer: true, watch: true, downloads: true, agents: true, calendar: true,
                                                    promethee: true, music: true, keepAwake: true)
                     == [.timer, .watch, .downloads, .agents, .calendar, .promethee, .music, .keepAwake],
                     "a focus session comes after shorter activities and before music")
        suite.expect(NotchSupport.compactActivities(timer: false, downloads: false, agents: false, calendar: false,
                                                    music: false).isEmpty, "without a session there is no strip")
    }

    // MARK: - The island's own methods, against controlled surroundings

    enum NotchPrometheeSupport {
        static var on = true
        static func showsActivity() -> Bool { on }
        static func departureFade(reduceMotion: Bool) -> TimeInterval { 0.02 }
    }
    final class PrometheeSessionService {
        static let shared = PrometheeSessionService()
        var state = PrometheeSessionState.noSession
    }
    class State {
        struct Panel { var isVisible = true }
        var panel: Panel? = Panel()
        struct Publisher { func send() {} }
        let objectWillChange = Publisher()
        var prometheeShown = false, prometheeDeparting = false, prometheeArrives = false
        var prometheeDepartureWork: DispatchWorkItem?
        var closed = true, music = false, refreshes = 0
        var compactActivity: NotchCompactActivity? { prometheeShown ? .promethee : music ? .music : nil }
        var compactActivityIsVisible: Bool { closed && compactActivity != nil }
        func syncMenuSpaceMonitoring() {}
        func refreshPresentation() { refreshes += 1 }
    }

    private static func transitions(_ suite: TestSuite) {
        let source = PrometheeSessionService.shared
        let running = PrometheeSessionState.running(elapsed: 5, title: nil)
        func wait() { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }
        let service = Service()
        service.syncPrometheeActivity()
        suite.expect(!service.prometheeShown && service.refreshes == 0, "no session leaves the island alone")

        source.state = running
        service.syncPrometheeActivity()
        suite.expect(service.prometheeShown && service.prometheeArrives && service.refreshes == 1,
                     "a session unfolds the resting island")
        source.state = .paused(elapsed: 5, title: nil)
        service.syncPrometheeActivity()
        suite.expect(service.prometheeShown && !service.prometheeDeparting && service.refreshes == 1,
                     "pausing keeps the strip where it is")

        source.state = .noSession
        service.syncPrometheeActivity()
        suite.expect(service.prometheeShown && service.prometheeDeparting && service.refreshes == 1,
                     "the strip fades before the wings fold")
        wait()
        suite.expect(!service.prometheeShown && !service.prometheeDeparting && service.refreshes == 2,
                     "the wings fold once it has faded")

        source.state = running
        service.syncPrometheeActivity()
        source.state = .noSession
        service.syncPrometheeActivity()
        source.state = running
        service.syncPrometheeActivity()
        wait()
        suite.expect(service.prometheeShown && !service.prometheeDeparting,
                     "a session back during the fade keeps its strip")

        NotchPrometheeSupport.on = false
        service.syncPrometheeActivity()
        wait()
        suite.expect(!service.prometheeShown, "turning the switch off takes a live session away")
        service.syncPrometheeActivity()
        suite.expect(!service.prometheeShown, "and it stays away while off")
        NotchPrometheeSupport.on = true

        service.music = true
        service.prometheeArrives = false
        service.syncPrometheeActivity()
        suite.expect(service.prometheeShown && !service.prometheeArrives, "over another strip it only takes its place")
        service.closed = false
        source.state = .noSession
        service.syncPrometheeActivity()
        suite.expect(!service.prometheeShown && !service.prometheeDeparting, "behind an open island it leaves at once")
    }
}
