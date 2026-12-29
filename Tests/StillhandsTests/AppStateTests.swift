import Foundation
import StillhandsCore
import Testing
@testable import Stillhands

@Suite struct AppStateTests {
    static func load(_ shortcut: Shortcut) throws -> Shortcut {
        let suite = "StillhandsTests-\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        store.set(try JSONEncoder().encode(shortcut), forKey: "shortcut")
        return AppState(store: store).shortcut
    }

    @Test func keepsASavedShortcut() throws {
        let saved = Shortcut("J", [.control, .option])
        #expect(try Self.load(saved) == saved)
    }

    @Test(arguments: [
        Shortcut("J", []),
        Shortcut("4", [.shift, .command]),
        Shortcut(keyCode: 0xFFFF, modifiers: [.control, .option]),
    ])
    func replacesADamagedShortcut(saved: Shortcut) throws {
        #expect(try Self.load(saved).validate() == nil)
    }
}
