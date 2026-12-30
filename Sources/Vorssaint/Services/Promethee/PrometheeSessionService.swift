// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine

/// Follows the focus session running in Promethee. The clock ticks here;
/// the database is read only when its write-ahead log changes, with a slow
/// check in case a change goes unnoticed. While Promethee is closed nothing
/// is read, because a session can stay open in its database.
///
/// Call it on the main thread. Files are watched and read on a private queue.
final class PrometheeSessionService: ObservableObject {
    static let shared = PrometheeSessionService()
    static let bundleIdentifier = "app.promethee"

    @Published private(set) var state = PrometheeSessionState.noSession

    private let database: String
    private let appIsRunning: () -> Bool
    private let fallback: TimeInterval
    private let queue = DispatchQueue(label: "com.vorssaint.promethee-session", qos: .utility)
    private var observers: [NSObjectProtocol] = []
    private var clock: Timer?
    private var fallbackTimer: Timer?
    private var session: PrometheeSession?
    private var started = false
    /// Changes whenever following starts or stops, so a late read is dropped.
    private var generation = 0
    // Only touched on `queue`.
    private var watcher: DispatchSourceFileSystemObject?
    private var readPending = false

    init(database: String = PrometheeSessionReader.database, fallback: TimeInterval = 15,
         appIsRunning: @escaping () -> Bool = PrometheeSessionService.isPrometheeRunning) {
        self.database = database
        self.fallback = fallback
        self.appIsRunning = appIsRunning
    }

    static func isPrometheeRunning() -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).contains { !$0.isTerminated }
    }

    func start() {
        guard !started else { return }
        started = true
        let center = NSWorkspace.shared.notificationCenter
        observers = [NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didTerminateApplicationNotification].map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard app?.bundleIdentifier == Self.bundleIdentifier else { return }
                self?.syncWithApp()
            }
        }
        syncWithApp()
    }

    func stop() {
        guard started else { return }
        started = false
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
        unfollow()
    }

    private func syncWithApp() {
        guard appIsRunning() else { unfollow(); return }
        if fallbackTimer == nil {
            generation += 1
            let timer = Timer(timeInterval: fallback, repeats: true) { [weak self] _ in self?.syncWithApp() }
            timer.tolerance = fallback / 5
            RunLoop.main.add(timer, forMode: .common)
            fallbackTimer = timer
        }
        let generation = generation
        queue.async { [weak self] in self?.refresh(generation) }
    }

    private func unfollow() {
        generation += 1
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        apply(nil)
        queue.async { [weak self] in self?.unwatch() }
    }

    private func apply(_ session: PrometheeSession?) {
        if session != self.session {
            clock?.invalidate()
            clock = nil
        }
        self.session = session
        updateState()
        let ticks = session != nil && session?.pauseStarted == nil
        if !ticks {
            clock?.invalidate()
            clock = nil
        } else if clock == nil {
            scheduleTick()
        }
    }

    /// One timer per second of the session, each set from the current time,
    /// so neither a late tick nor hours of clock drift add up. It fires a
    /// moment early and reads the clock that much ahead: like Promethee, the
    /// island shows whole seconds passed, and never one more than a second old.
    private func scheduleTick() {
        guard case .running(let elapsed, _) = session?.state(at: Date().addingTimeInterval(Self.lead)) else { return }
        // The margin keeps the read past the whole second.
        let wait = 1 - elapsed.truncatingRemainder(dividingBy: 1) + 0.005
        let timer = Timer(timeInterval: wait, repeats: false) { [weak self] _ in
            self?.updateState()
            self?.scheduleTick()
        }
        timer.tolerance = 0
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }

    private static let lead: TimeInterval = 0.05

    private func updateState() {
        let next = session?.state(at: Date().addingTimeInterval(Self.lead)) ?? .noSession
        if next != state { state = next }
    }

    // MARK: - On the queue

    private func refresh(_ generation: Int) {
        // Watching starts before reading, so no change falls in between.
        if watcher == nil { watch(generation) }
        let session = PrometheeSessionReader.read(database)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.generation == generation else { return }
            self.apply(session)
        }
    }

    private func watch(_ generation: Int) {
        let descriptor = open(database + "-wal", O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .extend, .delete, .rename], queue: queue)
        source.setEventHandler { [weak self, weak source] in
            guard let self, let source else { return }
            // SQLite replaced its log: the next read watches the new one.
            if !source.data.isDisjoint(with: [.delete, .rename]) { self.unwatch() }
            self.scheduleRead(generation)
        }
        source.setCancelHandler { close(descriptor) }
        watcher = source
        source.resume()
    }

    private func unwatch() {
        watcher?.cancel()
        watcher = nil
    }

    /// One save touches the log several times; read once for all of them.
    private func scheduleRead(_ generation: Int) {
        guard !readPending else { return }
        readPending = true
        queue.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self else { return }
            self.readPending = false
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == generation else { return }
                self.syncWithApp()
            }
        }
    }

    deinit {
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        clock?.invalidate()
        fallbackTimer?.invalidate()
        watcher?.cancel()
    }
}
