import SwiftUI
import LocalAuthentication
import UserNotifications

struct SettingsView: View {
    @ObservedObject var auth = AuthManager.shared
    @State private var biometricEnabled = UserDefaults.standard.bool(forKey: "biometricEnabled")
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var backgroundStyle: HomeBackgroundStyle = .animation
    
    var appVersion: String {
        return "1.0.181"
    }
    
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
                
                Section("Gestione utente") {
                    NavigationLink("Profilo e social") {
                        UserProfileView()
                    }
                    
                    if let nick = auth.nickname {
                        HStack {
                            Text("Nickname")
                            Spacer()
                            Text(nick)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    Button("Esci") {
                        auth.logout()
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
                
                Section("Notifiche") {
                    Button("Attiva notifiche") {
                        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                            print("=== Notifiche: \(granted) ===")
                            if granted {
                                DispatchQueue.main.async {
                                    UIApplication.shared.registerForRemoteNotifications()
                                }
                            }
                        }
                    }
                }
                
                Section("Sfondo Home") {
                    Picker("Stile", selection: $backgroundStyle) {
                        ForEach(HomeBackgroundStyle.allCases, id: \.self) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .onChange(of: backgroundStyle) { _, newValue in
                        UserDefaults.standard.set(newValue.rawValue, forKey: "homeBackgroundStyle")
                    }
                }
                
                Section("Informazioni") {
                    HStack {
                        Text("Versione")
                        Spacer()
                        Text(appVersion)
                            .foregroundStyle(.secondary)
                    }
                }
                
                // Menu nascosto solo per admin e moderatori
                if auth.userRole == "admin" || auth.userRole == "moderator" {
                    Section("Amministrazione") {
                        NavigationLink("Foto da moderare") {
                            AdminPhotosView()
                        }
                        NavigationLink("Segnalazioni") {
                            AdminReportsView()
                        }
                        NavigationLink("Richieste categorie") {
                            AdminCategoriesView()
                        }
                    }
                }
                
                if let deleteError {
                    Section {
                        Text(deleteError)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .onAppear {
                if let raw = UserDefaults.standard.string(forKey: "homeBackgroundStyle"),
                   let style = HomeBackgroundStyle(rawValue: raw) {
                    backgroundStyle = style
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
                Text("Verranno eliminati il tuo account e tutte le foto che hai caricato.")
            }
        }
    }
    
    func authenticateBiometric(completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?
        
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        
        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Attiva l'accesso biometrico") { success, _ in
            DispatchQueue.main.async { completion(success) }
        }
    }
    
    func deleteAccount() async {
        isDeleting = true
        deleteError = nil
        
        do {
            try await APIClient.shared.deleteAccount()
            auth.logout()
        } catch {
            deleteError = error.localizedDescription
            auth.logout()
        }
        
        isDeleting = false
    }
}
