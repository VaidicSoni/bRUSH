import Testing
import UIKit
@testable import brush

struct AppStoreLinkTests {
    @Test func appStoreURLPointsAtBrushListing() {
        #expect(AppStoreLink.url.absoluteString == "https://apps.apple.com/us/app/brush-drawing-challenges/id6814592606")
    }

    @Test func inviteMessageIncludesUsernameAndLink() {
        let message = AppStoreLink.inviteMessage(username: "meidad")
        #expect(message.contains("@meidad"))
        #expect(message.contains(AppStoreLink.url.absoluteString))
    }

    @Test func inviteMessageWithoutUsernameStillHasLink() {
        for name in [nil, "", "   "] as [String?] {
            let message = AppStoreLink.inviteMessage(username: name)
            #expect(!message.contains("@"))
            #expect(message.contains(AppStoreLink.url.absoluteString))
        }
    }

    @MainActor @Test func inviteTextIsSentToMessagingButNotToSaveImage() {
        let source = AppInviteActivityItemSource(username: "meidad")
        let vc = UIActivityViewController(activityItems: [source], applicationActivities: nil)
        let toMessages = source.activityViewController(vc, itemForActivityType: .message) as? String
        let toWhatsApp = source.activityViewController(vc, itemForActivityType: UIActivity.ActivityType("net.whatsapp.WhatsApp.ShareExtension")) as? String
        #expect(toMessages?.contains(AppStoreLink.url.absoluteString) == true)
        #expect(toWhatsApp?.contains("@meidad") == true)
        #expect(source.activityViewController(vc, itemForActivityType: .saveToCameraRoll) == nil)
        #expect(source.activityViewController(vc, itemForActivityType: .copyToPasteboard) == nil)
    }
}
