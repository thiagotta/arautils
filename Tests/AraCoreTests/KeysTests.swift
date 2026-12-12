import Testing
@testable import AraCore

@Suite struct KeysTests {
    @Test func addingModifiersKeepsTheKey() {
        let tab = KeyCombo(keyCode: KeyCode.tab, modifiers: .option)
        let shifted = tab.adding(.shift)
        #expect(shifted.keyCode == KeyCode.tab)
        #expect(shifted.modifiers == [.option, .shift])
        #expect(shifted != tab)
    }

    @Test func modifiersAreASet() {
        #expect(Modifiers([.option, .option]) == .option)
        #expect(!Modifiers.option.contains(.shift))
    }
}
