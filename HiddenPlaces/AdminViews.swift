import SwiftUI

struct AdminPhotosView: View {
    @State private var photos: [PendingPhoto] = []
    @State private var isLoading = false
    @State private var page = 0
    @State private var hasMore = true
    @State private var selectedIndex: Int?
    
    private let pageSize = 20
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 4) {
                ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                    AsyncImage(url: URL(string: photo.url)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(width: 100, height: 100)
                    .clipped()
                    .onTapGesture { selectedIndex = index }
                    .onAppear {
                        if index == photos.count - 1 && hasMore && !isLoading {
                            Task { await loadMore() }
                        }
                    }
                }
            }
            .padding(4)
        }
        .navigationTitle("Foto da moderare")
        .task { await loadMore() }
        .refreshable {
            photos = []
            page = 0
            hasMore = true
            await loadMore()
        }
        .fullScreenCover(isPresented: Binding(
            get: { selectedIndex != nil },
            set: { if !$0 { selectedIndex = nil } }
        )) {
            if let index = selectedIndex, index < photos.count {
                PhotoModerationDetailView(
                    photos: $photos,
                    currentIndex: index,
                    onClose: { selectedIndex = nil },
                    onModerate: { photo, action in
                        Task { await moderate(photo: photo, action: action) }
                    }
                )
            }
        }
    }
    
    func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        defer { isLoading = false }
        
        do {
            let newPhotos = try await APIClient.shared.fetchPendingPhotos(page: page, limit: pageSize)
            photos.append(contentsOf: newPhotos)
            hasMore = newPhotos.count == pageSize
            page += 1
        } catch {
            hasMore = false
        }
    }
    
    func moderate(photo: PendingPhoto, action: String) async {
        do {
            try await APIClient.shared.moderatePhoto(id: photo.id, action: action)
            if let idx = photos.firstIndex(where: { $0.id == photo.id }) {
                photos.remove(at: idx)
                // Se l'indice corrente è ancora valido, resta lì (la prossima foto scivola in quella posizione)
                if let current = selectedIndex, current >= photos.count {
                    selectedIndex = photos.isEmpty ? nil : photos.count - 1
                }
            }
        } catch {
            print(error)
        }
    }
}

struct PendingPhoto: Identifiable, Codable {
    let id: Int
    let url: String
    let nickname: String
    let userId: Int
    let filename: String
}

struct PhotoModerationDetailView: View {
    @Binding var photos: [PendingPhoto]
    let currentIndex: Int
    let onClose: () -> Void
    let onModerate: (PendingPhoto, String) -> Void
    
    @State private var offset: CGSize = .zero
    
    private var photo: PendingPhoto? {
        currentIndex < photos.count ? photos[currentIndex] : nil
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if let photo {
                AsyncImage(url: URL(string: photo.url)) { image in
                    image.resizable().aspectRatio(contentMode: .fit)
                } placeholder: {
                    ProgressView()
                }
                .offset(offset)
                .gesture(
                    DragGesture()
                        .onChanged { offset = $0.translation }
                        .onEnded { value in
                            if value.translation.width > 100 {
                                moderateAndAdvance("approve")
                            } else if value.translation.width < -100 {
                                moderateAndAdvance("reject")
                            } else {
                                withAnimation { offset = .zero }
                            }
                        }
                )
                
                VStack {
                    HStack {
                        Button {
                            onClose()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.title2)
                                .foregroundColor(.white)
                                .padding(12)
                                .background(Color.black.opacity(0.5))
                                .clipShape(Circle())
                        }
                        Spacer()
                    }
                    .padding()
                    
                    Spacer()
                    
                    HStack {
                        Button {
                            moderateAndAdvance("reject")
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.largeTitle)
                                .foregroundColor(.red)
                        }
                        Spacer()
                        Button {
                            moderateAndAdvance("approve")
                        } label: {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.largeTitle)
                                .foregroundColor(.green)
                        }
                    }
                    .padding(.horizontal, 40)
                    .padding(.bottom, 40)
                }
            } else {
                Text("Nessuna foto")
                    .foregroundColor(.white)
            }
        }
        .onTapGesture { onClose() }
    }
    
    private func moderateAndAdvance(_ action: String) {
        guard let photo else { return }
        onModerate(photo, action)
        withAnimation { offset = .zero }
        // La foto viene rimossa dall'array, la successiva occupa lo stesso indice
        // Se non ce ne sono più, chiudi
        if photos.isEmpty || currentIndex >= photos.count {
            onClose()
        }
    }
}

struct AdminReportsView: View {
    var body: some View {
        Text("Segnalazioni")
            .navigationTitle("Segnalazioni")
    }
}

struct AdminCategoriesView: View {
    var body: some View {
        Text("Richieste categorie")
            .navigationTitle("Nuove categorie")
    }
}
