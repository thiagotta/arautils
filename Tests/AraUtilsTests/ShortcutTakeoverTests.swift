import AraCore
import AraPlatform
import Foundation
import Testing

@MainActor private final class FakeMacOS {
    var on: Set<Int32> = [1, 2, 27, 220]
    var mark: [Int32] = []
    var guarded: [Int32] = []
    var hasGuard = true
    /// macOS ignores attempts to switch shortcuts off.
    var isStubborn = false
    /// Whether ever one was off without the mark and the guard knowing.
    var wasUnprotected = false
    private(set) var takeover: ShortcutTakeover!

    init() {
        var system = ShortcutTakeover.System(
            tellGuard: { [unowned self] in
                guard self.hasGuard else { return false }
                self.guarded = $0
                return true
            },
            remembered: { [unowned self] in self.mark }, remember: { [unowned self] in self.mark = $0 }
        )
        system.replaceable = { [FakeMacOS.commandTab: [1, 2], FakeMacOS.commandGrave: [27, 220]] }
        system.isEnabled = { [unowned self] in self.on.contains($0) }
        system.setEnabled = { [unowned self] isOn, id in
            if isOn { self.on.insert(id) } else if !self.isStubborn {
                if !self.mark.contains(id) || !self.guarded.contains(id) { self.wasUnprotected = true }
                self.on.remove(id)
            }
        }
        takeover = ShortcutTakeover(system: system)
    }

    static let commandTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .command)
    static let commandGrave = KeyCombo(keyCode: 50, modifiers: .command)
    static let optionTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .option)
    var isUntouched: Bool { on == [1, 2, 27, 220] && mark.isEmpty && guarded.isEmpty && takeover.taken.isEmpty }
}

@MainActor @Suite struct ShortcutTakeoverTests {
    @Test func onlyWhatIsUsedIsTakenAndEverythingComesBack() {
        let mac = FakeMacOS()
        #expect(mac.takeover.take([FakeMacOS.optionTab]))
        #expect(mac.isUntouched)
        #expect(mac.takeover.take([FakeMacOS.commandTab]))
        #expect(mac.on == [27, 220] && mac.mark == [1, 2] && mac.guarded == [1, 2])
        #expect(mac.takeover.take([FakeMacOS.commandTab, FakeMacOS.commandGrave]))
        #expect(mac.on.isEmpty)
        #expect(mac.takeover.take([FakeMacOS.commandGrave]))
        #expect(mac.on == [1, 2] && mac.mark == [27, 220] && mac.guarded == [27, 220])
        mac.takeover.release()
        #expect(mac.isUntouched && !mac.wasUnprotected)
    }

    @Test func whatWasOffStaysOff() {
        let mac = FakeMacOS()
        mac.on = [1, 2]
        #expect(mac.takeover.take([FakeMacOS.commandGrave]))
        mac.takeover.release()
        #expect(mac.on == [1, 2])
    }

    @Test func withoutAGuardNothingIsTaken() {
        let mac = FakeMacOS()
        mac.hasGuard = false
        #expect(!mac.takeover.take([FakeMacOS.commandTab]))
        #expect(mac.isUntouched)
    }

    @Test func whenMacOSDoesNotObeyNothingIsTaken() {
        let mac = FakeMacOS()
        mac.isStubborn = true
        #expect(!mac.takeover.take([FakeMacOS.commandTab]))
        #expect(mac.isUntouched)
    }

    @Test func whatSomethingElseSwitchedOnIsTakenAgain() {
        let mac = FakeMacOS()
        _ = mac.takeover.take([FakeMacOS.commandTab])
        mac.on.insert(1)
        #expect(mac.takeover.take([FakeMacOS.commandTab]))
        #expect(mac.on == [27, 220])
        mac.on.insert(1)
        mac.isStubborn = true
        #expect(!mac.takeover.take([FakeMacOS.commandTab]))
        #expect(mac.isUntouched)
    }

    @Test func anotherCopysMarkIsLeftAlone() {
        let mac = FakeMacOS()
        mac.mark = [1, 2]
        mac.takeover.release()
        #expect(mac.mark == [1, 2])
    }

    @Test func anEarlierRunIsCleanedUp() {
        let mac = FakeMacOS()
        mac.on = [27, 220]
        mac.mark = [1, 2]
        mac.takeover.recover()
        #expect(mac.isUntouched)
    }

    @Test func aLostGuardIsReplacedOrEverythingGivenBack() {
        let mac = FakeMacOS()
        _ = mac.takeover.take([FakeMacOS.commandTab])
        mac.on.formUnion([1, 2])
        #expect(mac.takeover.guardEnded())
        #expect(mac.on == [27, 220])
        mac.hasGuard = false
        #expect(!mac.takeover.guardEnded())
        #expect(mac.on == [1, 2, 27, 220] && mac.mark.isEmpty)
    }
}
