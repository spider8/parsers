import Testing
@testable import ParsersCore

@Test func versionIsSet() {
    #expect(!ParsersCore.version.isEmpty)
}
