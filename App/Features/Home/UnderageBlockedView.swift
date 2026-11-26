import SwiftUI

/// Explains the minimum age and lets users retry an inconclusive check.
struct UnderageBlockedView: View {
    var retry: (() -> Void)? = nil

    var body: some View {
        ZStack {
            HomeBackground()
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(BrushTheme.textBlue)
                    .accessibilityHidden(true)

                Text(retry == nil ? "You're not old enough to use bRUSH" : "Check your age range")
                    .font(BrushFont.title(26))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(BrushTheme.textBlue)

                Text(retry == nil
                     ? "bRUSH is for artists aged 13 and up. Thanks for stopping by — come back when you're a little older!"
                     : "bRUSH needs a shared age range of 13 or older. Check Age Range for Apps in your Apple Account settings, then try again.")
                    .font(BrushFont.body(17))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(BrushTheme.textBlue.opacity(0.8))
                    .padding(.horizontal, 32)

                if let retry {
                    Button("Try Again", action: retry)
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
    }
}

#Preview {
    UnderageBlockedView()
}
