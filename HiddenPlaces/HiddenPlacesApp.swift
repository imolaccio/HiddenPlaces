import SwiftUI

@main
struct HiddenPlacesApp: App {
    @StateObject private var auth = AuthManager.shared
    
    var body: some Scene {
        WindowGroup {
            if auth.isLoggedIn {
                HomeView()
            } else {
                LoginView()
            }
        }
    }
}

