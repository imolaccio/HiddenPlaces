import SwiftUI

enum HomeBackgroundStyle: String, CaseIterable {
    case animation = "animation"
    case black = "black"
    case white = "white"
    case randomPhoto = "randomPhoto"
    
    var displayName: String {
        switch self {
        case .animation: return "Animazione"
        case .black: return "Nero"
        case .white: return "Bianco (segue Dark Mode)"
        case .randomPhoto: return "Foto casuale dal server"
        }
    }
}

struct HomeView: View {
    @State private var photos: [String] = []
    @State private var currentUrl: String = ""
    @State private var nextUrl: String = ""
    @State private var opacity: Double = 1.0
    @State private var isVisible = true
    @State private var backgroundStyle: HomeBackgroundStyle = .animation
    @State private var fixedPhotoUrl: String?
    @State private var index = 0
    
    var body: some View {
        NavigationStack {
            ZStack {
                backgroundView
                
                VStack {
                    Spacer()
                    HStack(spacing: 28) {
                        navIcon("map", destination: HiddenPlacesMapView())
                        navIcon("square.grid.2x2", destination: CategoriesView())
                        navIcon("plus", destination: AddPlaceView())
                        navIcon("message", destination: UserMessagesView())
                        navIcon("gearshape", destination: SettingsView())
                    }
                    .padding(.bottom, 50)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                isVisible = true
                loadBackgroundPreference()
            }
            .onDisappear { isVisible = false }
            .task {
                await loadPhotos()
                startSlideshow()
            }
        }
    }
    
    func startSlideshow() {
        guard !photos.isEmpty else { return }
        currentUrl = photos[0]
        index = 1
        
        Timer.scheduledTimer(withTimeInterval: 3.5, repeats: true) { _ in
            guard isVisible, backgroundStyle == .animation else { return }
            loadAndTransition()
        }
    }
    
    func loadAndTransition() {
        let next = photos[index % photos.count]
        index += 1
        
        // Precarica la prossima
        let loader = AsyncImage(url: URL(string: next))
        
        // Quando è pronta, fai la transizione
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeInOut(duration: 0.8)) {
                opacity = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                currentUrl = next
                withAnimation(.easeInOut(duration: 0.8)) {
                    opacity = 1
                }
            }
        }
    }
    
    @ViewBuilder
    var backgroundView: some View {
        switch backgroundStyle {
        case .animation:
            ZStack {
                Color.black.ignoresSafeArea()
                if !currentUrl.isEmpty {
                    AsyncImage(url: URL(string: currentUrl)) { phase in
                        if case .success(let image) = phase {
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .ignoresSafeArea()
                                .opacity(opacity)
                        }
                    }
                }
            }
        case .black:
            Color.black.ignoresSafeArea()
        case .white:
            Color(UIColor.systemBackground).ignoresSafeArea()
        case .randomPhoto:
            if let url = fixedPhotoUrl {
                AsyncImage(url: URL(string: url)) { phase in
                    if case .success(let image) = phase {
                        image.resizable().aspectRatio(contentMode: .fill).ignoresSafeArea()
                    } else {
                        Color.black.ignoresSafeArea()
                    }
                }
                .overlay(Color.black.opacity(0.25))
            } else {
                Color.black.ignoresSafeArea()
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
                .background(.ultraThinMaterial.opacity(0.4))
                .clipShape(Circle())
        }
    }
    
    func loadBackgroundPreference() {
        if let raw = UserDefaults.standard.string(forKey: "homeBackgroundStyle"),
           let style = HomeBackgroundStyle(rawValue: raw) {
            backgroundStyle = style
        }
    }
    
    func loadPhotos() async {
        do {
            let result = try await APIClient.shared.fetchPhotos()
            if !result.isEmpty {
                photos = result.map { $0.url }
                fixedPhotoUrl = result.randomElement()?.url
            } else {
                photos = samplePhotos()
            }
        } catch {
            photos = samplePhotos()
        }
    }
    
    func samplePhotos() -> [String] {
        (1...6).map { "https://picsum.photos/900/1600?\($0)" }
    }
}
