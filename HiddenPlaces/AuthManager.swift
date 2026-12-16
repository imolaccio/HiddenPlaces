import Foundation
import AuthenticationServices
import SwiftUI

class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published var isLoggedIn = false
    @Published var currentUserId: Int?
    @Published var nickname: String?
    @Published var authProvider: String? // "apple" o "google"
    @Published var userRole: String? // "admin", "moderator", "user"
    
    private let userIdKey = "currentUserId"
    private let nicknameKey = "nickname"
    private let providerKey = "authProvider"
    private let externalIdKey = "externalUserId" // identificativo opaco Apple/Google
    private let roleKey = "userRole"
    
    init() {
        if let id = UserDefaults.standard.object(forKey: userIdKey) as? Int {
            currentUserId = id
            nickname = UserDefaults.standard.string(forKey: nicknameKey)
            authProvider = UserDefaults.standard.string(forKey: providerKey)
            userRole = UserDefaults.standard.string(forKey: roleKey)
            isLoggedIn = true
        }
    }
    
    func handleSignIn(result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            if let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                let externalId = credential.user
                Task {
                    await registerOrLogin(externalId: externalId, provider: "apple", suggestedNick: nil)
                }
            }
        case .failure(let error):
            print("Sign in with Apple failed: \(error.localizedDescription)")
        }
    }
    
    func handleGoogleSignIn(externalId: String, suggestedNick: String? = nil) {
        Task {
            await registerOrLogin(externalId: externalId, provider: "google", suggestedNick: suggestedNick)
        }
    }
    
    private func registerOrLogin(externalId: String, provider: String, suggestedNick: String?) async {
        do {
            let result = try await APIClient.shared.registerOrLogin(
                externalId: externalId,
                provider: provider,
                nickname: suggestedNick
            )
            await MainActor.run {
                saveSession(
                    userId: result.userId,
                    nickname: result.nickname,
                    provider: provider,
                    externalId: externalId,
                    token: result.token,
                    expiresAt: result.expiresAt,
                    role: result.role
                )
            }
        } catch {
            print("Login server error: \(error.localizedDescription)")
        }
    }
    
    private func saveSession(userId: Int, nickname: String, provider: String, externalId: String, token: String? = nil, expiresAt: Int? = nil, role: String? = nil) {
        currentUserId = userId
        self.nickname = nickname
        authProvider = provider
        userRole = role ?? "user"
        isLoggedIn = true
        
        UserDefaults.standard.set(userId, forKey: userIdKey)
        UserDefaults.standard.set(nickname, forKey: nicknameKey)
        UserDefaults.standard.set(provider, forKey: providerKey)
        UserDefaults.standard.set(externalId, forKey: externalIdKey)
        UserDefaults.standard.set(userRole, forKey: roleKey)
        
        if let token {
            UserDefaults.standard.set(token, forKey: "authToken")
            if let deviceToken = UserDefaults.standard.string(forKey: "deviceToken") {
                Task {
                    try? await APIClient.shared.registerDevice(token: deviceToken)
                }
            }
        }
        if let expiresAt {
            UserDefaults.standard.set(expiresAt, forKey: "tokenExpires")
        }
    }
    
    func isSessionValid() -> Bool {
        let expires = UserDefaults.standard.integer(forKey: "tokenExpires")
        if expires == 0 { return true }
        return Date().timeIntervalSince1970 < Double(expires)
    }
    
    func updateNickname(_ newNick: String) {
        nickname = newNick
        UserDefaults.standard.set(newNick, forKey: nicknameKey)
    }
    
    func logout() {
        currentUserId = nil
        nickname = nil
        authProvider = nil
        isLoggedIn = false
        UserDefaults.standard.removeObject(forKey: userIdKey)
        UserDefaults.standard.removeObject(forKey: nicknameKey)
        UserDefaults.standard.removeObject(forKey: providerKey)
        UserDefaults.standard.removeObject(forKey: externalIdKey)
        UserDefaults.standard.removeObject(forKey: "authToken")
        UserDefaults.standard.removeObject(forKey: "tokenExpires")
        
        // Pulisce la cache di rete per evitare token vecchi in memoria
        URLCache.shared.removeAllCachedResponses()
        URLSession.shared.configuration.urlCache?.removeAllCachedResponses()
    }
}


