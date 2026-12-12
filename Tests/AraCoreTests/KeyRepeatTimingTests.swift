import Testing
@testable import AraCore

@Suite struct KeyRepeatTimingTests {
    @Test func defaultsMatchAnUntouchedSystem() {
        let timing = KeyRepeatTiming()
        #expect(timing.isEnabled)
        #expect(abs(timing.initialDelay - 25.0 / 60) < 1e-9)
        #expect(abs(timing.interval - 0.1) < 1e-9)
    }

    @Test func customValuesAreSixtiethsOfASecond() {
        let timing = KeyRepeatTiming(initialKeyRepeat: 15, keyRepeat: 2)
        #expect(abs(timing.initialDelay - 0.25) < 1e-9)
        #expect(abs(timing.interval - 2.0 / 60) < 1e-9)
        #expect(timing.isEnabled)
    }

    @Test func nonsenseValuesFallBackToDefaults() {
        #expect(KeyRepeatTiming(initialKeyRepeat: 0, keyRepeat: -3) == KeyRepeatTiming())
    }

    @Test func theOffPositionDisablesRepeat() {
        #expect(!KeyRepeatTiming(initialKeyRepeat: 300_000, keyRepeat: 6).isEnabled)
        #expect(!KeyRepeatTiming(initialKeyRepeat: 25, keyRepeat: 300_000).isEnabled)
    }
}
