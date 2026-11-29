import SwiftUI

struct UserProfileView: View {
    @ObservedObject var auth = AuthManager.shared
    @State private var nickname = ""
    @State private var instagram = ""
    @State private var facebook = ""
    @State private var twitter = ""
    @State private var website = ""
    @State private var showDeleteConfirm = false
    @State private var isSaving = false
    @State private var message = ""
    
    var body: some View {
        Form {
            Section("Nickname") {
                TextField("Nickname", text: $nickname)
            }
            
            Section("Social") {
                TextField("Instagram", text: $instagram)
                TextField("Facebook", text: $facebook)
                TextField("X / Twitter", text: $twitter)
                TextField("Sito web", text: $website)
            }
            
            Section {
                Button("Salva") {
                    Task { await saveProfile() }
                }
                .disabled(isSaving)
            }
            
            Section {
                Button("Cancella account", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
            
            if !message.isEmpty {
                Section {
                    Text(message)
                        .foregroundStyle(message.contains("Errore") ? .red : .green)
                }
            }
        }
        .navigationTitle("Profilo")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            nickname = auth.nickname ?? ""
        }
        .alert("Cancella account", isPresented: $showDeleteConfirm) {
            Button("Annulla", role: .cancel) { }
            Button("Cancella", role: .destructive) {
                Task { await deleteAccount() }
            }
        } message: {
            Text("Questa azione è irreversibile. Verranno eliminate le tue foto.")
        }
    }
    
    func saveProfile() async {
        isSaving = true
        message = ""
        do {
            try await APIClient.shared.updateProfile(
                nickname: nickname,
                instagram: instagram,
                facebook: facebook,
                twitter: twitter,
                website: website
            )
            auth.updateNickname(nickname)
            message = "Profilo aggiornato"
        } catch {
            message = "Errore: \(error.localizedDescription)"
        }
        isSaving = false
    }
    
    func deleteAccount() async {
        do {
            try await APIClient.shared.deleteAccount()
            auth.logout()
        } catch {
            message = "Errore: \(error.localizedDescription)"
        }
    }
}
