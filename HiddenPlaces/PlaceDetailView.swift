import SwiftUI
import MapKit
import PhotosUI

struct PlaceDetailView: View {
    let place: Place
    @ObservedObject private var auth = AuthManager.shared
    @State private var showReport = false
    @State private var showAddPhoto = false
    @State private var showComments = false
    @State private var photoGroups: [PhotoGroup] = []
    @State private var selectedPhoto: PlacePhoto?
    @State private var photoToDelete: PlacePhoto?
    @State private var showDeleteConfirm = false
    @State private var profileToShow: ProfileTarget?
    
    private var currentUserId: Int? {
        auth.currentUserId
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Mostra foto dalla tabella photos O image_url del luogo
                if !photoGroups.isEmpty {
                    ForEach(photoGroups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            Button {
                                print("Apro profilo: userId=\(group.userId), nick=\(group.nickname)")
                                profileToShow = ProfileTarget(userId: group.userId, nickname: group.nickname)
                            } label: {
                                Text(group.nickname)
                                    .font(.headline)
                            }
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(group.photos) { photo in
                                        ZStack(alignment: .topTrailing) {
                                            AsyncImage(url: URL(string: photo.url)) { phase in
                                                if case .success(let image) = phase {
                                                    image.resizable().aspectRatio(contentMode: .fill)
                                                } else {
                                                    Color.gray.opacity(0.3)
                                                }
                                            }
                                            .frame(width: 120, height: 90)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .onTapGesture { selectedPhoto = photo }
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else if let imageUrl = place.imageUrl, !imageUrl.isEmpty {
                    AsyncImage(url: URL(string: imageUrl)) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        default:
                            Color.gray.opacity(0.3)
                        }
                    }
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                if let lat = place.latitude, let lon = place.longitude {
                    Map(position: .constant(.region(MKCoordinateRegion(
                        center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                    )))) {
                        Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
                    }
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    
                    Button {
                        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                        let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
                        mapItem.name = place.name
                        mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
                    } label: {
                        Label("Apri in Mappe", systemImage: "map")
                    }
                    .buttonStyle(.bordered)
                }
                
                Text(place.name)
                    .font(.title)
                    .bold()
                
                InteractiveStarRating(targetType: "place", targetId: place.id)
                
                if let description = place.description {
                    Text(description)
                }
                
                Button {
                    showComments = true
                } label: {
                    Label("Commenti", systemImage: "bubble.left.and.bubble.right")
                }
                .buttonStyle(.bordered)
                
                if let history = place.history {
                    Text(history)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                
                HStack(spacing: 12) {
                    Button {
                        showAddPhoto = true
                    } label: {
                        Label("Aggiungi foto", systemImage: "photo.badge.plus")
                    }
                    .buttonStyle(.bordered)
                }
                
                if !place.analyses.isEmpty {
                    NavigationLink("Vedi analisi") {
                        AnalysisView(analyses: place.analyses)
                    }
                }
                
                Button("Segnala") {
                    showReport = true
                }
                .buttonStyle(.bordered)
            }
            .padding()
        }
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showReport) {
            ReportView(type: "place", targetId: place.id)
        }
        .sheet(isPresented: $showAddPhoto) {
            AddPhotoView(placeId: place.id) {
                Task { await loadPhotos() }
            }
        }
        .sheet(isPresented: $showComments) {
            NavigationStack {
                CommentsSection(targetType: "place", targetId: place.id)
                    .padding()
                    .navigationTitle("Commenti")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Chiudi") { showComments = false }
                        }
                    }
            }
        }

        .sheet(item: $profileToShow) { target in
            NavigationStack {
                UserPublicProfileView(userId: target.userId, nickname: target.nickname)
            }
        }
        .fullScreenCover(item: $selectedPhoto) { photo in
            PhotoPagerView(
                groups: photoGroups,
                startPhoto: photo,
                currentUserId: currentUserId
            ) { photoToDelete in
                self.photoToDelete = photoToDelete
                showDeleteConfirm = true
            }
        }
        .alert("Elimina foto", isPresented: $showDeleteConfirm) {
            Button("Annulla", role: .cancel) { photoToDelete = nil }
            Button("Elimina", role: .destructive) {
                if let photo = photoToDelete {
                    Task {
                        do {
                            try await APIClient.shared.deletePhoto(photoId: photo.id)
                            await loadPhotos()
                        } catch {
                            print("Errore cancellazione: \(error.localizedDescription)")
                        }
                        photoToDelete = nil
                    }
                }
            }
        } message: {
            Text("Vuoi davvero eliminare questa foto?")
        }
        .task {
            await loadPhotos()
        }
    }
    
    func loadPhotos() async {
        photoGroups = (try? await APIClient.shared.fetchPlacePhotos(placeId: place.id)) ?? []
    }
}

struct PhotoPagerView: View {
    let groups: [PhotoGroup]
    let startPhoto: PlacePhoto
    let currentUserId: Int?
    let onDelete: (PlacePhoto) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var currentIndex = 0
    @State private var profileToShow: ProfileTarget?
    @State private var messageToShow: MessageTarget?
    @State private var showOverlays = true
    @State private var showComments = false
    
    private var allPhotos: [PlacePhoto] {
        groups.flatMap { $0.photos }
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            TabView(selection: $currentIndex) {
                ForEach(allPhotos.indices, id: \.self) { index in
                    AsyncImage(url: URL(string: allPhotos[index].url)) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        showOverlays.toggle()
                                    }
                                }
                        case .failure:
                            Image(systemName: "photo")
                                .foregroundStyle(.white)
                        default:
                            ProgressView()
                        }
                    }
                    .tag(index)
                    .id(allPhotos[index].id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: showOverlays ? .always : .never))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            
            if showOverlays {
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.largeTitle)
                                .foregroundStyle(.white)
                                .padding()
                        }
                    }
                    Spacer()
                    
                    if currentIndex < allPhotos.count {
                        let photo = allPhotos[currentIndex]
                        VStack(spacing: 12) {
                            HStack {
                                if let group = groups.first(where: { $0.photos.contains(where: { $0.id == photo.id }) }) {
                                    Button {
                                        profileToShow = ProfileTarget(userId: group.userId, nickname: group.nickname)
                                    } label: {
                                        Text(group.nickname)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(.ultraThinMaterial)
                                            .cornerRadius(8)
                                    }
                                }
                                Spacer()
                                
                                Button {
                                    showComments = true
                                } label: {
                                    Image(systemName: "bubble.left.and.bubble.right")
                                        .font(.title2)
                                        .foregroundStyle(.white)
                                        .padding(10)
                                        .background(.ultraThinMaterial)
                                        .clipShape(Circle())
                                }
                                
                                Button {
                                    if let group = groups.first(where: { $0.photos.contains(where: { $0.id == photo.id }) }) {
                                        messageToShow = MessageTarget(userId: group.userId, nickname: group.nickname, photoUrl: photo.url)
                                    }
                                } label: {
                                    Image(systemName: "paperplane")
                                        .font(.title2)
                                        .foregroundStyle(.white)
                                        .padding(10)
                                        .background(.ultraThinMaterial)
                                        .clipShape(Circle())
                                }
                                
                                if let group = groups.first(where: { $0.photos.contains(where: { $0.id == photo.id }) }),
                                   group.userId == currentUserId {
                                    Button {
                                        onDelete(photo)
                                        dismiss()
                                    } label: {
                                        Image(systemName: "trash.circle.fill")
                                            .font(.title)
                                            .foregroundStyle(.red)
                                            .padding()
                                    }
                                }
                            }
                            
                            InteractiveStarRating(targetType: "photo", targetId: photo.id)
                                .padding(.horizontal)
                                .background(.ultraThinMaterial)
                                .cornerRadius(8)
                        }
                        .padding(.bottom, 70)
                    }
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            if let index = allPhotos.firstIndex(where: { $0.id == startPhoto.id }) {
                currentIndex = index
            }
        }
        .sheet(item: $profileToShow) { target in
            NavigationStack {
                UserPublicProfileView(userId: target.userId, nickname: target.nickname)
            }
        }
        .sheet(item: $messageToShow) { target in
            MessageView(toUserId: target.userId, placeId: 0, placeName: target.nickname, photoUrl: target.photoUrl)
        }
        .sheet(isPresented: $showComments) {
            if currentIndex < allPhotos.count {
                NavigationStack {
                    CommentsSection(targetType: "photo", targetId: allPhotos[currentIndex].id)
                        .padding()
                        .navigationTitle("Commenti")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Chiudi") { showComments = false }
                            }
                        }
                }
            }
        }
    }
}

struct ProfileTarget: Identifiable {
    let id = UUID()
    let userId: Int
    let nickname: String
}

struct MessageTarget: Identifiable {
    let id = UUID()
    let userId: Int
    let nickname: String
    let photoUrl: String?
}

struct AddPhotoView: View {
    let placeId: Int
    let onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var uploadedCount = 0
    @State private var totalCount = 0
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                PhotosPicker(selection: $selectedPhotos, maxSelectionCount: 10, matching: .images) {
                    VStack {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.largeTitle)
                        Text(selectedPhotos.isEmpty ? "Seleziona foto (max 10)" : "\(selectedPhotos.count) foto selezionate")
                            .padding(.top, 8)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                    .background(Color.gray.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                if isLoading {
                    ProgressView("Caricamento \(uploadedCount)/\(totalCount)...")
                }
                
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Aggiungi foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Carica") {
                        Task { await uploadAll() }
                    }
                    .disabled(selectedPhotos.isEmpty || isLoading)
                }
            }
        }
    }
    
    func uploadAll() async {
        isLoading = true
        errorMessage = nil
        totalCount = selectedPhotos.count
        uploadedCount = 0
        
        for item in selectedPhotos {
            do {
                if let data = try await item.loadTransferable(type: Data.self) {
                    _ = try await APIClient.shared.uploadPhoto(placeId: placeId, imageData: data)
                    uploadedCount += 1
                }
            } catch {
                errorMessage = "Errore su una foto: \(error.localizedDescription)"
                // Continua con le altre
            }
        }
        
        isLoading = false
        if errorMessage == nil {
            onComplete()
            dismiss()
        }
    }
}

struct MessageView: View {
    let toUserId: Int
    let placeId: Int
    let placeName: String
    var photoUrl: String? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    @State private var isLoading = false
    @State private var showSuccess = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let photoUrl, let url = URL(string: photoUrl) {
                        HStack {
                            AsyncImage(url: url) { phase in
                                if case .success(let image) = phase {
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } else {
                                    Color.gray
                                }
                            }
                            .frame(width: 60, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            
                            Text("Messaggio relativo a questa foto")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Messaggio da te a \(placeName)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section {
                    TextField("Scrivi il messaggio...", text: $message, axis: .vertical)
                        .lineLimit(4...8)
                }
            }
            .navigationTitle(photoUrl != nil ? "Messaggio sulla foto" : "Messaggio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Invia") {
                        Task { await send() }
                    }
                    .disabled(message.isEmpty || isLoading)
                }
            }
            .alert("Messaggio inviato", isPresented: $showSuccess) {
                Button("OK") { dismiss() }
            }
        }
    }
    
    func send() async {
        guard toUserId > 0 else {
            print("Errore: destinatario non valido (toUserId=\(toUserId))")
            return
        }
        print("Invio a toUserId=\(toUserId)")
        isLoading = true
        do {
            try await APIClient.shared.sendMessage(toUserId: toUserId, placeId: placeId, message: message, photoUrl: photoUrl)
            showSuccess = true
        } catch {
            print("Errore invio: \(error.localizedDescription)")
        }
        isLoading = false
    }
}
