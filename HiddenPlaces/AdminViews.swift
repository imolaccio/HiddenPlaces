import SwiftUI

struct AdminPhotosView: View {
    @State private var photos: [PendingPhoto] = []
    @State private var isLoading = false
    @State private var page = 0
    @State private var hasMore = true
    @State private var selectedPhoto: PendingPhoto?
    
    private let pageSize = 20
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 4) {
                ForEach(photos) { photo in
                    AsyncImage(url: URL(string: photo.url)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(width: 100, height: 100)
                    .clipped()
                    .onTapGesture { selectedPhoto = photo }
                    .onAppear {
                        if photo.id == photos.last?.id && hasMore && !isLoading {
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
        .fullScreenCover(item: $selectedPhoto) { photo in
            PhotoModerationDetailView(photo: photo) { action in
                Task { await moderate(photo: photo, action: action) }
                selectedPhoto = nil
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
            photos.removeAll { $0.id == photo.id }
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
    let photo: PendingPhoto
    let onAction: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var offset: CGSize = .zero
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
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
                            onAction("approve")
                        } else if value.translation.width < -100 {
                            onAction("reject")
                        } else {
                            withAnimation { offset = .zero }
                        }
                    }
            )
            
            VStack {
                Spacer()
                HStack {
                    Button {
                        onAction("reject")
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundColor(.red)
                    }
                    Spacer()
                    Button {
                        onAction("approve")
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundColor(.green)
                    }
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 40)
            }
        }
        .onTapGesture { dismiss() }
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
