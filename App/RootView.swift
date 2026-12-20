import SwiftUI
import DeclaredAgeRange

/// Requires a shared age range of 13 or older before starting the signed-in experience.
struct RootView: View {
    @State private var ageGate = AgeGate()
    @State private var ageCheckAttempt = 0
    @Environment(\.requestAgeRange) private var requestAgeRange

    var body: some View {
        ZStack {
            switch ageGate.status {
            case .blocked:
                UnderageBlockedView()
            case .unverified:
                UnderageBlockedView {
                    ageCheckAttempt += 1
                }
            case .pending, .checking:
                ZStack {
                    HomeBackground()
                        .ignoresSafeArea()
                    ProgressView()
                }
            case .allowed:
                AuthenticationGateView()
            }
        }
        .task(id: ageCheckAttempt) {
            #if DEBUG && targetEnvironment(simulator)
            // The Simulator often has no Apple Account with a declared age, and
            // a "Don't Share" answer is remembered by the system, so the gate
            // can't be passed while developing. Debug Simulator builds skip it;
            // Release builds and real devices always run the check. Set the
            // SKIP_AGE_GATE environment variable to 0 in the scheme to test
            // the real gate in the Simulator.
            if ProcessInfo.processInfo.environment["SKIP_AGE_GATE"] != "0" {
                ageGate.allowForDevelopment()
                return
            }
            #endif
            await ageGate.verify { minimumAge in
                try await requestAgeRange(ageGates: minimumAge)
            }
        }
    }
}

private struct AuthenticationGateView: View {
    @StateObject private var auth = AuthService.shared
    @StateObject private var signInViewModel = ProfileViewModel()

    var body: some View {
        if auth.isRestoringSession {
            // Hold on a neutral screen while Firebase restores any persisted
            // session, so we don't flash the sign-in screen for a user who
            // is actually already signed in.
            ZStack {
                HomeBackground()
                    .ignoresSafeArea()
                ProgressView()
            }
        } else if auth.user != nil {
            MainTabView()
                .task(id: auth.user?.id) {
                    // Request notification permission in-context, only once the
                    // user is signed in, then set up the daily reminder.
                    NotificationManager.shared.requestPermission()
                    NotificationManager.shared.scheduleNextReminder()
                }
        } else {
            NavigationStack {
                SignInProfileView(viewModel: signInViewModel)
            }
        }
    }
}

/// The signed-in experience: the four primary tabs.
struct MainTabView: View {
    var body: some View {
        TabView {
            // 1. Home Tab
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Home", systemImage: "house")
            }

            // 2. Drawings Tab
            NavigationStack {
                DrawingsGridView()
            }
            .tabItem {
                VStack {
                    Image(systemName: "pencil.and.outline")
                        .overlay(
                            Circle()
                                .stroke(Color.accentColor, lineWidth: 2)
                                .frame(width: 32, height: 32)
                        )
                    Text("Drawings")
                }
            }

            // 3. Friends Tab
            NavigationStack {
                FriendsView()
            }
            .tabItem {
                Label("Friends", systemImage: "person.2")
            }

            // 4. Profile Tab
            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person.crop.circle")
            }
        }
    }
}
