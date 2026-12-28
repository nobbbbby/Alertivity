import OSLog
import SwiftUI

/// Both distributions use the published index so wiki updates reach existing installs.
struct HelpLink: View {
    @Environment(\.openURL) private var openURL
    private static let wiki = URL(string: "https://github.com/nobbbbby/Alertivity/wiki")!

    var body: some View {
        Button("help.alertivity") {
            Self.open(using: openURL)
        }
        .keyboardShortcut("?", modifiers: .command)
        .accessibilityIdentifier("help.alertivity")
    }

    static func open(using action: OpenURLAction) {
        action(wiki) { accepted in
            if accepted {
                AppLogger.lifecycle.info("Handed Alertivity Help to the browser")
            } else {
                AppLogger.lifecycle.error("Failed to open Alertivity Help")
            }
        }
    }
}
