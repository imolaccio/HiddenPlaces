import SwiftUI

struct UserPublicProfileView: View {
    @Environment(\.dismiss) private var dismiss
    let userId: Int
    let nickname: String
    
    @State private var places: [Place] = []
    @State private var galleries: [UserGallery] = []
    @State private var instagram: String?
    @State private var facebook: String?
    @State private var twitter: String?
    @State private var website: String?
    @State private var showMessage = false
    @State private var isLoading = true
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text(nickname)
                    .font(.largeTitle)
                    .bold()
                
                if isLoading {
                    ProgressView()
                } else {
                    // Social
                    if instagram != nil || facebook != nil || twitter != nil || website != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Social")
                                .font(.headline)
                            
                            if let ig = instagram, !ig.isEmpty {
                                Link(destination: URL(string: "https://instagram.com/\(ig)")!) {
                                    Label(ig, systemImage: "camera")
                                }
                            }
                            if let fb = facebook, !fb.isEmpty {
                                Link(destination: URL(string: "https://facebook.com/\(fb)")!) {
                                    Label(fb, systemImage: "f.circle")
                                }
                            }
                            if let tw = twitter, !tw.isEmpty {
                                Link(destination: URL(string: "https://x.com/\(tw)")!) {
                                    Label(tw, systemImage: "x.circle")
                                }
                            }
                            if let web = website, !web.isEmpty {
                                Link(destination: URL(string: web)!) {
                                    Label("Sito web", systemImage: "link")
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(12)
                    }
                    
                    // Luoghi
                    if !places.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Luoghi aggiunti")
                                .font(.headline)
                            
                            ForEach(places) { place in
                                NavigationLink(destination: PlaceDetailView(place: place)) {
                                    Text(place.name)
                                        .padding(.vertical, 4)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(12)
                    }
                    
                    NavigationLink(destination: UserGalleryView(userId: userId, nickname: nickname)) {
                        Label("Gallerie foto", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    
                    Button {
                        showMessage = true
                    } label: {
                        Label("Invia messaggio", systemImage: "message")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
        .navigationTitle(nickname)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Chiudi") { dismiss() }
            }
        }
        .sheet(isPresented: $showMessage) {
            MessageView(toUserId: userId, placeId: 0, placeName: "Messaggio a \(nickname)")
        }
        .task {
            await loadProfile()
        }
    }
    
    func loadProfile() async {
        // Per ora carica solo i luoghi
        // In futuro si può aggiungere un endpoint per i social
        places = (try? await APIClient.shared.fetchUserPlaces(userId: userId)) ?? []
        galleries = (try? await APIClient.shared.fetchUserGalleries(userId: userId)) ?? []
        isLoading = false
    }
}
