import SwiftUI

struct UserGalleryView: View {
    let userId: Int
    let nickname: String
    
    @State private var categories: [UserGalleryCategory] = []
    @State private var isLoading = true
    
    var body: some View {
        content
            .navigationTitle("Gallerie di \(nickname)")
            .task { await load() }
    }
    
    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView()
        } else if categories.isEmpty {
            ContentUnavailableView("Nessuna foto", systemImage: "photo")
        } else {
            List {
                ForEach(categories) { category in
                    Section(category.categoryName) {
                        ForEach(category.places) { place in
                            NavigationLink(destination: placeDetail(for: place, categoryId: category.categoryId)) {
                                HStack {
                                    Text(place.placeName)
                                    Spacer()
                                    Text("\(place.photoCount)")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    
    private func placeDetail(for place: UserGalleryPlace, categoryId: Int) -> PlaceDetailView {
        let p = Place(
            id: place.placeId,
            name: place.placeName,
            categoryId: categoryId
        )
        return PlaceDetailView(place: p)
    }
    
    private func load() async {
        categories = (try? await APIClient.shared.fetchUserGalleryTree(userId: userId)) ?? []
        isLoading = false
    }
}
