import SwiftUI
import Testing
@testable import Alertivity

@MainActor
struct HelpLinkTests {
    @Test func opensPublishedWikiIndex() {
        var destination: URL?
        HelpLink.open(using: OpenURLAction { url in
            destination = url
            return .handled
        })
        #expect(destination?.absoluteString == "https://github.com/nobbbbby/Alertivity/wiki")
    }
}
