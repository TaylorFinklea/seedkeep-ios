import Foundation
import Testing
@testable import Seedkeep

@Suite("Seedkeep links")
struct SeedkeepLinksTests {
    @Test("support and privacy point at the public site")
    func links() {
        #expect(SeedkeepLinks.support.absoluteString == "https://seedkeep.app/support")
        #expect(SeedkeepLinks.privacy.absoluteString == "https://seedkeep.app/privacy")
    }
}
