import AraCore
import Testing

@Suite struct GuardProtocolTests {
    @Test func theLastCompleteLineCounts() {
        #expect(GuardProtocol.taken(in: GuardProtocol.line([1, 2])) == [1, 2])
        #expect(GuardProtocol.taken(in: "1 2\n1 2 27 220\n") == [1, 2, 27, 220])
        #expect(GuardProtocol.taken(in: "1 2\n\n").isEmpty, "everything given back")
        #expect(GuardProtocol.taken(in: "1 2\n27 2") == [1, 2], "cut off in the middle")
        #expect(GuardProtocol.taken(in: "").isEmpty)
        #expect(GuardProtocol.taken(in: "1 2").isEmpty)
    }

    @Test func otherShortcutsAreNeverTouched() {
        #expect(GuardProtocol.taken(in: "64 1 x -5 99999999999\n") == [1])
        #expect(GuardProtocol.line([64, 27]) == "27\n")
    }
}
