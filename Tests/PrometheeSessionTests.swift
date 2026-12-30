// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import SQLite3

/// Reads made-up databases only, never the one Promethee keeps on this Mac.
enum PrometheeSessionTests {
    private static let schema = """
        CREATE TABLE sessions (id TEXT PRIMARY KEY, task TEXT, started_at INTEGER NOT NULL, ended_at INTEGER,
            total_pause_ms INTEGER NOT NULL DEFAULT 0, pause_started_at INTEGER, deleted INTEGER NOT NULL DEFAULT 0,
            parked_at INTEGER, resumed_gap_ms INTEGER NOT NULL DEFAULT 0);
        """

    static func run(_ suite: TestSuite) {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("vorssaint-promethee-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        elapsed(suite, folder)
        selection(suite, folder)
        unreadable(suite, folder)
        service(suite, folder)
        precision(suite, folder)
    }

    private static func elapsed(_ suite: TestSuite, _ folder: URL) {
        let now = Date(timeIntervalSince1970: 10_000)
        func state(_ name: String, _ values: String) -> PrometheeSessionState? {
            let path = folder.appendingPathComponent(name + ".db").path
            let db = open(path)
            defer { sqlite3_close(db) }
            exec(suite, db, schema + """
                INSERT INTO sessions (id, task, started_at, total_pause_ms, pause_started_at, resumed_gap_ms)
                VALUES ('a', 'Focus', 9000000, \(values));
                """)
            return PrometheeSessionReader.read(path)?.state(at: now)
        }
        suite.expect(state("plain", "0, NULL, 0") == .running(elapsed: 1000, title: "Focus"),
                     "a session without pauses counts from its start")
        suite.expect(state("one", "120500, NULL, 0") == .running(elapsed: 879.5, title: "Focus"),
                     "a finished pause is taken out")
        suite.expect(state("current", "0, 9400000, 0") == .paused(elapsed: 400, title: "Focus"),
                     "a pause under way stops the clock where it began")
        suite.expect(state("again", "100000, 9400000, 0") == .paused(elapsed: 300, title: "Focus"),
                     "a later pause also takes out the earlier ones")
        suite.expect(state("gap", "100000, NULL, 200000") == .running(elapsed: 700, title: "Focus"),
                     "the time a session was set aside is taken out")
        suite.expect(state("ahead", "2000000, NULL, 0") == .running(elapsed: 0, title: "Focus"),
                     "elapsed time is never negative")

        // Two pauses in a row, as Promethee saves them.
        var session = PrometheeSession(title: nil, started: 0, pauseStarted: nil, totalPause: 0, resumedGap: 0)
        func at(_ seconds: Double) -> PrometheeSessionState { session.state(at: Date(timeIntervalSince1970: seconds)) }
        session.pauseStarted = 60_000
        suite.expect(at(70) == at(90) && at(90) == .paused(elapsed: 60, title: nil), "a paused clock stands still")
        session.pauseStarted = nil
        session.totalPause = 30_000
        suite.expect(at(90) == .running(elapsed: 60, title: nil), "resuming goes on from where it stopped")
        session.pauseStarted = 100_000
        suite.expect(at(500) == .paused(elapsed: 70, title: nil), "a second pause stops the clock again")
        session.pauseStarted = nil
        session.totalPause = 430_000
        suite.expect(at(510) == .running(elapsed: 80, title: nil), "several pauses add up")
    }

    private static func selection(_ suite: TestSuite, _ folder: URL) {
        let path = folder.appendingPathComponent("selection.db").path
        let db = open(path)
        defer { sqlite3_close(db) }
        exec(suite, db, schema)
        suite.expect(PrometheeSessionReader.read(path) == nil, "an empty table has no session")
        exec(suite, db, """
            INSERT INTO sessions (id, task, started_at, ended_at) VALUES ('ended', 'x', 5000, 6000);
            INSERT INTO sessions (id, task, started_at, deleted) VALUES ('deleted', 'x', 4000, 1);
            INSERT INTO sessions (id, task, started_at, parked_at) VALUES ('parked', 'x', 3000, 3500);
            """)
        suite.expect(PrometheeSessionReader.read(path) == nil, "ended, deleted and parked sessions are not live")
        exec(suite, db, """
            INSERT INTO sessions (id, task, started_at) VALUES ('old', 'Old', 1000);
            INSERT INTO sessions (id, task, started_at) VALUES ('new', '  ', 2000);
            """)
        let session = PrometheeSessionReader.read(path)
        suite.expect(session?.started == 2000, "the latest live session wins")
        suite.expect(session != nil && session?.title == nil, "a blank title reads as none")
    }

    private static func unreadable(_ suite: TestSuite, _ folder: URL) {
        let missing = folder.appendingPathComponent("missing.db").path
        suite.expect(PrometheeSessionReader.read(missing) == nil, "a missing database has no session")
        suite.expect(!FileManager.default.fileExists(atPath: missing), "reading never creates the database")

        let garbage = folder.appendingPathComponent("garbage.db")
        try? Data(repeating: 0x41, count: 4096).write(to: garbage)
        suite.expect(PrometheeSessionReader.read(garbage.path) == nil, "a file that is no database has no session")

        for (name, sql) in [
            ("no-table", "CREATE TABLE other (id TEXT);"),
            ("no-column", """
                CREATE TABLE sessions (id TEXT, task TEXT, started_at INTEGER, ended_at INTEGER);
                INSERT INTO sessions VALUES ('a', 'x', 1000, NULL);
                """),
            ("text-start", schema + "INSERT INTO sessions (id, started_at) VALUES ('a', '2026-12-30');"),
            ("text-pause", schema + "INSERT INTO sessions (id, started_at, pause_started_at) VALUES ('a', 1, 'yes');"),
        ] {
            let path = folder.appendingPathComponent(name + ".db").path
            let db = open(path)
            exec(suite, db, sql)
            sqlite3_close(db)
            suite.expect(PrometheeSessionReader.read(path) == nil, "an unexpected layout has no session: \(name)")
        }
    }

    /// Follows a database in write-ahead mode, as Promethee's is, with the
    /// slow check out of reach so only the file watch can notice a change.
    private static func service(_ suite: TestSuite, _ folder: URL) {
        let path = folder.appendingPathComponent("live.db").path
        let db = open(path)
        defer { sqlite3_close(db) }
        let start = Int64(Date().timeIntervalSince1970 * 1000) - 100_000
        exec(suite, db, "PRAGMA journal_mode = WAL;" + schema
            + "INSERT INTO sessions (id, task, started_at) VALUES ('a', 'Live', \(start));")

        let closed = PrometheeSessionService(database: path, fallback: 3600, appIsRunning: { false })
        closed.start()
        _ = wait(0.3) { false }
        suite.expect(closed.state == .noSession, "a session left open is hidden while Promethee is closed")
        closed.stop()

        let service = PrometheeSessionService(database: path, fallback: 3600, appIsRunning: { true })
        service.start()
        defer { service.stop() }
        func running() -> TimeInterval? {
            if case .running(let elapsed, "Live") = service.state { return elapsed }
            return nil
        }
        suite.expect(wait(5) { running() != nil }, "a live session is found")
        let first = running() ?? 0
        suite.expect(wait(5) { (running() ?? 0) > first }, "the clock ticks without a change in the database")

        exec(suite, db, "UPDATE sessions SET pause_started_at = \(start + 50_000);")
        suite.expect(wait(5) { service.state == .paused(elapsed: 50, title: "Live") },
                     "a pause made in Promethee stops the clock")
        exec(suite, db, "UPDATE sessions SET pause_started_at = NULL, total_pause_ms = 40000;")
        suite.expect(wait(5) { running() != nil }, "a resume made in Promethee starts it again")
        let expected = Date().timeIntervalSince1970 - Double(start) / 1000 - 40
        suite.expectClose(running() ?? 0, expected, "elapsed time after a resume", tol: 1)

        exec(suite, db, "UPDATE sessions SET ended_at = \(start + 90_000);")
        suite.expect(wait(5) { service.state == .noSession }, "ending the session clears it")
        exec(suite, db, "UPDATE sessions SET ended_at = NULL;")
        suite.expect(wait(5) { running() != nil }, "a session is followed again")
        service.stop()
        suite.expect(service.state == .noSession, "stopping clears the session")
        exec(suite, db, "UPDATE sessions SET task = 'Later';")
        _ = wait(0.5) { false }
        suite.expect(service.state == .noSession, "nothing is published after a stop")
    }

    /// The clock the island shows, against the session's true time and the
    /// whole seconds Promethee shows, sampled through a pause and a resume.
    private static func precision(_ suite: TestSuite, _ folder: URL) {
        let path = folder.appendingPathComponent("precision.db").path
        let db = open(path)
        defer { sqlite3_close(db) }
        func now() -> Double { Date().timeIntervalSince1970 }
        // Starts just short of a whole second, the hardest place to pause.
        let start = Int64(now() * 1000) - 3_597_900
        exec(suite, db, "PRAGMA journal_mode = WAL;" + schema
            + "INSERT INTO sessions (id, started_at) VALUES ('a', \(start));")
        let service = PrometheeSessionService(database: path, fallback: 3600, appIsRunning: { true })
        service.start()
        defer { service.stop() }
        var pausedAt: Double?
        var pausedFor = 0.0
        func sample(_ seconds: Double) -> (time: Double, whole: Int, samples: Int) {
            var worst = (time: 0.0, whole: 0, samples: 0)
            let end = now() + seconds
            while now() < end {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                let truth = (pausedAt ?? now()) - Double(start) / 1000 - pausedFor
                guard let shown = NotchPrometheeSupport.Reading(service.state) else { continue }
                let parts = NotchPrometheeSupport.clockText(shown.elapsed).split(separator: ":").compactMap { Int($0) }
                let clock = parts.reduce(0) { $0 * 60 + $1 }
                worst = (max(worst.time, abs(truth - Double(clock))), max(worst.whole, abs(Int(truth) - clock)),
                         worst.samples + 1)
            }
            return worst
        }
        func check(_ gap: (time: Double, whole: Int, samples: Int), _ when: String) {
            suite.expect(gap.samples > 20 && gap.time <= 1 && gap.whole <= 1,
                         "the shown clock stays within a second \(when): \(gap)")
        }
        suite.expect(wait(5) { service.state != .noSession }, "the session is found")
        check(sample(3), "while running, past the hour")

        let pause = Int64(now() * 1000)
        pausedAt = Double(pause) / 1000
        exec(suite, db, "UPDATE sessions SET pause_started_at = \(pause);")
        check(sample(1.2), "through a pause")
        suite.expect(NotchPrometheeSupport.Reading(service.state)?.paused == true, "the pause was seen")

        let resumed = Int64(now() * 1000)
        exec(suite, db, "UPDATE sessions SET pause_started_at = NULL, total_pause_ms = \(resumed - pause);")
        pausedFor = Double(resumed - pause) / 1000
        pausedAt = nil
        // Until the change is read, the clock may trail by that moment more,
        // yet by no more than one of the seconds Promethee shows.
        suite.expect(sample(0.5).whole <= 1, "resuming never leaves the clock two seconds behind")
        check(sample(2.2), "after a resume")
    }

    private static func wait(_ seconds: TimeInterval, until condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() {
            guard Date() < deadline else { return false }
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        return true
    }

    private static func open(_ path: String) -> OpaquePointer? {
        var db: OpaquePointer?
        sqlite3_open(path, &db)
        return db
    }

    private static func exec(_ suite: TestSuite, _ db: OpaquePointer?, _ sql: String) {
        suite.expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK, "fixture SQL runs")
    }
}
