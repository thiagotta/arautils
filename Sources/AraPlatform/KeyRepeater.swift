import AppKit
import AraCore

extension KeyRepeatTiming {
    /// The user's current keyboard settings.
    public static var system: KeyRepeatTiming {
        let defaults = UserDefaults.standard
        return KeyRepeatTiming(
            initialKeyRepeat: defaults.object(forKey: "InitialKeyRepeat") as? Int,
            keyRepeat: defaults.object(forKey: "KeyRepeat") as? Int
        )
    }
}

/// Repeats an action while a key stays physically down.
///
/// Global shortcuts fire once per press, so holding ⇥ in the switcher would otherwise move one
/// step and stop. This follows the delay and rate from the user's keyboard settings and checks the
/// real key state before every repeat, so a missed key-up can never leave it running.
@MainActor
public final class KeyRepeater {
    private var timer: Timer?
    private let timing: () -> KeyRepeatTiming

    public init(timing: @escaping () -> KeyRepeatTiming = { .system }) {
        self.timing = timing
    }

    /// Starts repeating `action` for the key that was just pressed, replacing any repeat in
    /// progress. Repeating stops when the key is released or `whileTrue` turns false.
    public func begin(keyCode: UInt32, whileTrue condition: @escaping @MainActor () -> Bool, action: @escaping @MainActor () -> Void) {
        stop()
        let timing = timing()
        guard timing.isEnabled else { return }
        schedule(after: timing.initialDelay, repeats: false) { [weak self] in
            guard let self, Self.isDown(keyCode), condition() else {
                self?.stop()
                return
            }
            action()
            self.schedule(after: timing.interval, repeats: true) { [weak self] in
                guard Self.isDown(keyCode), condition() else {
                    self?.stop()
                    return
                }
                action()
            }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func schedule(after interval: TimeInterval, repeats: Bool, _ body: @escaping @MainActor () -> Void) {
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: repeats) { _ in
            MainActor.assumeIsolated { body() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private static func isDown(_ keyCode: UInt32) -> Bool {
        CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(keyCode))
    }
}
