import Foundation
import AuthenticationServices
import SwiftUI

class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published var isLoggedIn = false
    @Published var currentUserId: Int?
    @Published var nickname: String?
    @Published var authProvider: String? // "apple" o "google"
    
    private let userIdKey = "currentUserId"
    private let nicknameKey = "nickname"
    private let providerKey = "authProvider"
    private let externalIdKey = "externalUserId" // identificativo opaco Apple/Google
    
    init() {
        if let id = UserDefaults.standard.object(forKey: userIdKey) as? Int {
            currentUserId = id
            nickname = UserDefaults.standard.string(forKey: nicknameKey)
            authProvider = UserDefaults.standard.string(forKey: providerKey)
            isLoggedIn = true
        }
    }
    
    func handleSignIn(result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            if let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                let externalId = credential.user // identificativo opaco Apple
                let numericId = abs(externalId.hashValue % 1_000_000)
                
                // Non salviamo nome/cognome/email. Solo nick generico se vuoto.
                let nick = "Utente\(numericId % 10000)"
                saveSession(userId: numericId, nickname: nick, provider: "apple", externalId: externalId)
            }
        case .failure(let error):
            print("Sign in with Apple failed: \(error.localizedDescription)")
        }
    }
    
    func handleGoogleSignIn(externalId: String, suggestedNick: String? = nil) {
        let numericId = abs(externalId.hashValue % 1_000_000)
        let nick = suggestedNick ?? "Utente\(numericId % 10000)"
        saveSession(userId: numericId, nickname: nick, provider: "google", externalId: externalId)
    }
    
    private func saveSession(userId: Int, nickname: String, provider: String, externalId: String, token: String? = nil, expiresAt: String? = nil) {
        currentUserId = userId
        self.nickname = nickname
        authProvider = provider
        isLoggedIn = true
        
        UserDefaults.standard.set(userId, forKey: userIdKey)
        UserDefaults.standard.set(nickname, forKey: nicknameKey)
        UserDefaults.standard.set(provider, forKey: providerKey)
        UserDefaults.standard.set(externalId, forKey: externalIdKey)
        
        if let token {
            UserDefaults.standard.set(token, forKey: "authToken")
        }
        if let expiresAt {
            UserDefaults.standard.set(expiresAt, forKey: "tokenExpires")
        }
    }
    
    func isSessionValid() -> Bool {
        guard let expires = UserDefaults.standard.string(forKey: "tokenExpires") else { return true }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let date = formatter.date(from: expires) else { return false }
        return date > Date()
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
    }
}


