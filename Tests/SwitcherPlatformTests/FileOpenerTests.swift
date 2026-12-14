import Foundation
import Testing
import UniformTypeIdentifiers
@testable import SwitcherPlatform

@MainActor @Suite struct FileOpenerTests {
    private func types(_ names: String...) -> Set<UTType>? {
        FileOpener.types(of: names.map { URL(fileURLWithPath: "/nowhere/" + $0, isDirectory: $0.hasSuffix("/")) })
    }

    /// None of these exist, so nothing but the names can have been used.
    @Test func theNameTellsTheKind() {
        #expect(types("a.png", "b.PNG", "c.txt") == [.png, .plainText])
        #expect(types("Folder/") == [.folder])
        #expect(types("Version 1.2/") == [.folder], "that is no extension")
    }

    @Test func withoutAKnownKindNothingOpensIt() {
        #expect(types("README") == nil)
        #expect(types("a.png", "b.qqqzzz") == nil)
    }
}
