import SwiftUI
import MapKit
import PhotosUI

struct PlaceDetailView: View {
    let place: Place
    @ObservedObject private var auth = AuthManager.shared
    @State private var showReport = false
    @State private var showAddPhoto = false
    @State private var showMessage = false
    @State private var selectedPhotoIndex: Int?
    @State private var photos: [PlacePhoto] = []
    
    private var currentUserId: Int? {
        auth.currentUserId
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Mostra foto dalla tabella photos O image_url del luogo
                if !photos.isEmpty {
                    PhotoGalleryView(
                        photos: photos,
                        selectedIndex: $selectedPhotoIndex,
                        currentUserId: currentUserId
                    ) { photoId in
                        Task {
                            try? await APIClient.shared.deletePhoto(photoId: photoId)
                            await loadPhotos()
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
                }
                
                Text(place.name)
                    .font(.title)
                    .bold()
                
                if let description = place.description {
                    Text(description)
                }
                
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
                    
                    Button {
                        showMessage = true
                    } label: {
                        Label("Messaggio", systemImage: "message")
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
        .sheet(isPresented: $showMessage) {
            MessageView(placeId: place.id, placeName: place.name)
        }
        .fullScreenCover(isPresented: Binding(
            get: { selectedPhotoIndex != nil },
            set: { if !$0 { selectedPhotoIndex = nil } }
        )) {
            if let index = selectedPhotoIndex, index < photos.count {
                FullScreenPhotoView(photos: photos, startIndex: index)
            }
        }
        .task {
            await loadPhotos()
        }
    }
    
    func loadPhotos() async {
        photos = (try? await APIClient.shared.fetchPlacePhotos(placeId: place.id)) ?? []
    }
}

struct PlacePhoto: Identifiable, Codable {
    let id: Int
    let url: String
    let userId: Int?
    let username: String?
    let createdAt: String?
    
    enum CodingKeys: String, CodingKey {
        case id, url
        case userId = "user_id"
        case username
        case createdAt = "created_at"
    }
}

struct PhotoGalleryView: View {
    let photos: [PlacePhoto]
    @Binding var selectedIndex: Int?
    var currentUserId: Int? = nil
    var onDelete: ((Int) -> Void)? = nil
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(photos.indices, id: \.self) { index in
                    let photo = photos[index]
                    let canDelete = currentUserId != nil && photo.userId == currentUserId
                    
                    VStack(alignment: .leading, spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            AsyncImage(url: URL(string: photo.url)) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                default:
                                    Color.gray.opacity(0.3)
                                }
                            }
                            .frame(width: 120, height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture { selectedIndex = index }
                            
                            if canDelete {
                                Button {
                                    onDelete?(photo.id)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.white)
                                        .background(Circle().fill(.black.opacity(0.6)))
                                        .padding(4)
                                }
                            }
                        }
                        
                        if let username = photo.username {
                            Text(username)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

struct FullScreenPhotoView: View {
    let photos: [PlacePhoto]
    let startIndex: Int
    @Environment(\.dismiss) private var dismiss
    @State private var currentIndex: Int
    
    init(photos: [PlacePhoto], startIndex: Int) {
        self.photos = photos
        self.startIndex = startIndex
        _currentIndex = State(initialValue: startIndex)
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            TabView(selection: $currentIndex) {
                ForEach(photos.indices, id: \.self) { index in
                    AsyncImage(url: URL(string: photos[index].url)) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        default:
                            ProgressView()
                        }
                    }
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            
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
                
                if let username = photos[currentIndex].username {
                    Text(username)
                        .foregroundStyle(.white)
                        .padding(.bottom, 40)
                }
            }
        }
    }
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
    let placeId: Int
    let placeName: String
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    @State private var isLoading = false
    @State private var showSuccess = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Messaggio per il creatore di \(placeName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Section {
                    TextField("Scrivi il messaggio...", text: $message, axis: .vertical)
                        .lineLimit(4...8)
                }
            }
            .navigationTitle("Messaggio")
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
        isLoading = true
        try? await APIClient.shared.sendMessage(placeId: placeId, message: message)
        isLoading = false
        showSuccess = true
    }
}
