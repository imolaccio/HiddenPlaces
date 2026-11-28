import SwiftUI

struct HomeView: View {
    @State private var photos: [String] = []
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                FadingScatteredPhotos(photos: photos)
                
                VStack {
                    Text("HiddenPlaces")
                        .font(.title)
                        .bold()
                        .foregroundStyle(.white)
                        .padding(.top, 70)
                        .shadow(radius: 8)
                    
                    Spacer()
                    
                    HStack(spacing: 28) {
                        navIcon("map", destination: HiddenPlacesMapView())
                        navIcon("square.grid.2x2", destination: CategoriesView())
                        navIcon("plus", destination: AddPlaceView())
                        navIcon("gearshape", destination: SettingsView())
                    }
                    .padding(.bottom, 50)
                }
            }
            .navigationBarHidden(true)
            .task {
                await loadPhotos()
            }
        }
    }
    
    @ViewBuilder
    func navIcon<Destination: View>(_ systemName: String, destination: Destination) -> some View {
        NavigationLink {
            destination
        } label: {
            Image(systemName: systemName)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(.ultraThinMaterial.opacity(0.25))
                .clipShape(Circle())
        }
    }
    
    func loadPhotos() async {
        do {
            let result = try await APIClient.shared.fetchPhotos()
            photos = result.isEmpty ? samplePhotos() : result.map { $0.url }
        } catch {
            photos = samplePhotos()
        }
    }
    
    func samplePhotos() -> [String] {
        (1...12).map { "https://picsum.photos/400/300?\($0)" }
    }
}

struct FadingScatteredPhotos: View {
    let photos: [String]
    
    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                
                ZStack {
                    ForEach(Array(photos.prefix(9).enumerated()), id: \.offset) { index, url in
                        let phase = (time * 0.15 + Double(index) * 0.7).truncatingRemainder(dividingBy: 2 * .pi)
                        let opacity = (sin(phase) + 1) / 2 * 0.75 + 0.15   // fade tra ~0.15 e 0.9
                        let scale = 0.85 + (sin(phase) + 1) / 2 * 0.2
                        
                        let angle = Double(index) * 22 - 50
                        let x = sin(Double(index) * 1.3) * geo.size.width * 0.32
                        let y = cos(Double(index) * 0.9) * geo.size.height * 0.28
                        let size: CGFloat = 110 + CGFloat(index % 3) * 25
                        
                        AsyncImage(url: URL(string: url)) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            default:
                                Color.gray.opacity(0.2)
                            }
                        }
                        .frame(width: size, height: size * 0.72)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .rotationEffect(.degrees(angle))
                        .scaleEffect(scale)
                        .opacity(opacity)
                        .offset(x: x, y: y)
                        .shadow(color: .black.opacity(0.45), radius: 10, x: 3, y: 5)
                        .animation(.easeInOut(duration: 1.2), value: opacity)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }
}
