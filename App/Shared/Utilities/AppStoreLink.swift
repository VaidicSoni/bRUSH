import UIKit

/// App Store listing and the invite text attached to shared content.
enum AppStoreLink {
    static let url = URL(string: "https://apps.apple.com/us/app/brush-drawing-challenges/id6814592606")!

    /// Message sent alongside shared cards, e.g. in Messages or WhatsApp. The App Store URL
    /// is inline so every target app linkifies it (and Messages shows a rich preview).
    static func inviteMessage(username: String?) -> String {
        let handle = username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let addMe = handle.isEmpty ? "" : " Add me as a friend: @\(handle)"
        return "Draw with me on bRUSH, a daily drawing challenge!\(addMe)\n\(url.absoluteString)"
    }
}

/// Share-sheet text item carrying the App Store invite. Omitted for activities where
/// extra text is meaningless or unwanted (saving/printing the image, copying it).
final class AppInviteActivityItemSource: NSObject, UIActivityItemSource {
    static let excludedActivityTypes: Set<UIActivity.ActivityType> = [
        .saveToCameraRoll, .print, .assignToContact, .copyToPasteboard, .addToReadingList
    ]

    let message: String

    init(username: String?) {
        self.message = AppStoreLink.inviteMessage(username: username)
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        message
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        if let activityType, Self.excludedActivityTypes.contains(activityType) { return nil }
        return message
    }
}
