// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import SQLite3

/// Reads the live session from Promethee's own database, never writing to it.
enum PrometheeSessionReader {
    static let database = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Promethee/promethee.db").path

    private static let query = """
        SELECT task, started_at, pause_started_at, total_pause_ms, resumed_gap_ms FROM sessions
        WHERE ended_at IS NULL AND deleted = 0 AND parked_at IS NULL
        ORDER BY started_at DESC LIMIT 1
        """

    /// Nil when there is no live session, and when the database is missing,
    /// busy or laid out differently. The connection closes after each read,
    /// so it never holds back Promethee's checkpoints.
    static func read(_ path: String) -> PrometheeSession? {
        var db: OpaquePointer?
        // SQLite hands back a connection to close even when opening fails.
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK else {
            return nil
        }
        sqlite3_busy_timeout(db, 500)
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW,
              let started = integer(statement, 1),
              let totalPause = integer(statement, 3),
              let resumedGap = integer(statement, 4) else { return nil }
        let pauseStarted = integer(statement, 2)
        guard pauseStarted != nil || sqlite3_column_type(statement, 2) == SQLITE_NULL else { return nil }
        let title = sqlite3_column_text(statement, 0)
            .map { String(cString: $0).trimmingCharacters(in: .whitespacesAndNewlines) }
        return PrometheeSession(title: title?.isEmpty == true ? nil : title, started: started,
                                pauseStarted: pauseStarted, totalPause: totalPause, resumedGap: resumedGap)
    }

    /// SQLite columns take any type, and would read text as zero.
    private static func integer(_ statement: OpaquePointer?, _ column: Int32) -> Int64? {
        sqlite3_column_type(statement, column) == SQLITE_INTEGER ? sqlite3_column_int64(statement, column) : nil
    }
}
