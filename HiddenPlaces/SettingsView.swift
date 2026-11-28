import SwiftUI
import LocalAuthentication

struct SettingsView: View {
    @ObservedObject var auth = AuthManager.shared
    @State private var biometricEnabled = UserDefaults.standard.bool(forKey: "biometricEnabled")
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Accesso") {
                    Toggle("Accesso biometrico", isOn: $biometricEnabled)
                        .onChange(of: biometricEnabled) { _, newValue in
                            if newValue {
                                authenticateBiometric { success in
                                    if success {
                                        UserDefaults.standard.set(true, forKey: "biometricEnabled")
                                    } else {
                                        biometricEnabled = false
                                    }
                                }
                            } else {
                                UserDefaults.standard.set(false, forKey: "biometricEnabled")
                            }
                        }
                    
                    if biometricEnabled {
                        Text("Potrai sbloccare l'app con Face ID / Touch ID senza rifare il login.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section("Account") {
                    if let nick = auth.nickname {
                        HStack {
                            Text("Nickname")
                            Spacer()
                            Text(nick)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text("Cancella account")
                        }
                    }
                    .disabled(isDeleting)
                }
                
                if let deleteError {
                    Section {
                        Text(deleteError)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Impostazioni")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Cancella account", isPresented: $showDeleteConfirm) {
                Button("Annulla", role: .cancel) { }
                Button("Cancella", role: .destructive) {
                    Task { await deleteAccount() }
                }
            } message: {
                Text("Verranno eliminati il tuo account e tutte le foto che hai caricato. I luoghi resteranno visibili senza le tue foto e con l'indicazione \"utente eliminato\".")
            }
        }
    }
    
    func authenticateBiometric(completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?
        
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Attiva l'accesso biometrico") { success, _ in
                DispatchQueue.main.async {
                    completion(success)
                }
            }
        } else {
            completion(false)
        }
    }
    
    func deleteAccount() async {
        guard let userId = auth.currentUserId else { return }
        isDeleting = true
        deleteError = nil
        
        do {
            try await APIClient.shared.deleteAccount(userId: userId)
            auth.logout()
        } catch {
            deleteError = error.localizedDescription
        }
        
        isDeleting = false
    }
}
