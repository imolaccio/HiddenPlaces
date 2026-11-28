import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @ObservedObject var auth = AuthManager.shared
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "map.fill")
                .font(.system(size: 80))
                .foregroundStyle(.blue)
            
            Text("HiddenPlaces")
                .font(.largeTitle.bold())
            
            Text("Accedi per aggiungere luoghi e gestire le tue foto")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            
            // Sign in with Apple
            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                auth.handleSignIn(result: result)
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 50)
            .padding(.horizontal, 40)
            
            // Accedi con Google (pulsante custom)
            Button {
                // Login di test - in produzione usare Google Sign-In SDK
                auth.handleGoogleSignIn(externalId: "google_test_\(UUID().uuidString.prefix(8))")
            } label: {
                HStack {
                    Image(systemName: "g.circle.fill")
                    Text("Accedi con Google")
                        .fontWeight(.medium)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Color.white)
                .foregroundStyle(.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                )
                .cornerRadius(8)
            }
            .padding(.horizontal, 40)
            
            Spacer()
        }
        .padding()
    }
}

