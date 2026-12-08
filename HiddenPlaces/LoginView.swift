import SwiftUI
import AuthenticationServices
import GoogleSignIn

struct LoginView: View {
    @ObservedObject var auth = AuthManager.shared
    @State private var currentPhotoIndex = 0
    @State private var photos: [String] = []
    
    let timer = Timer.publish(every: 4.5, on: .main, in: .common).autoconnect()
    
    var body: some View {
        ZStack {
            if photos.isEmpty {
                Color.black.ignoresSafeArea()
            } else {
                TabView(selection: $currentPhotoIndex) {
                    ForEach(photos.indices, id: \.self) { index in
                        AsyncImage(url: URL(string: photos[index])) { phase in
                            if case .success(let image) = phase {
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .ignoresSafeArea()
                            } else {
                                Color.black
                            }
                        }
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea()
            }
            
            VStack(spacing: 0) {
                Spacer()
                
                Text("HiddenPlaces")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(radius: 10)
                
                Text("Scopri luoghi nascosti")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.top, 8)
                
                Spacer()
                
                VStack(spacing: 14) {
                    SignInWithAppleButton(.continue) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { result in
                        auth.handleSignIn(result: result)
                    }
                    .signInWithAppleButtonStyle(.white)
                    .frame(height: 54)
                    .cornerRadius(12)
                    
                    Button {
                        signInWithGoogle()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "g.circle.fill")
                                .font(.title2)
                            Text("Continua con Google")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(.white)
                        .foregroundStyle(.black)
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 28)
                
                Text("Continuando accetti i Termini di servizio e l'Informativa sulla privacy.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                    .padding(.top, 20)
                    .padding(.bottom, 40)
            }
        }
        .onReceive(timer) { _ in
            withAnimation(.easeInOut(duration: 1.0)) {
                currentPhotoIndex += 1
            }
        }
        .task {
            await loadBackgroundPhotos()
        }
    }
    
    func signInWithGoogle() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = windowScene.windows.first?.rootViewController else {
            return
        }
        
        GIDSignIn.sharedInstance.signIn(withPresenting: rootVC) { result, error in
            if let error {
                print("Google Sign-In error: \(error.localizedDescription)")
                return
            }
            
            guard let user = result?.user,
                  let userId = user.userID else { return }
            
            let nick = user.profile?.name ?? "Utente Google"
            auth.handleGoogleSignIn(externalId: userId, suggestedNick: nick)
        }
    }
    
    func loadBackgroundPhotos() async {
        do {
            let result = try await APIClient.shared.fetchPhotos()
            photos = result.isEmpty ? samplePhotos() : result.map { $0.url }
        } catch {
            photos = samplePhotos()
        }
    }
    
    func samplePhotos() -> [String] {
        (1...5).map { "https://picsum.photos/800/1400?\($0)" }
    }
}