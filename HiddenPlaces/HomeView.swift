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
    @State private var currentIndex = 0
    @State private var nextIndex = 1
    @State private var isVisible = true
    @State private var showBlur = false
    @State private var crossfadeProgress: Double = 0
    @State private var backgroundStyle: HomeBackgroundStyle = .animation
    @State private var fixedPhotoUrl: String?
    
    let timer = Timer.publish(every: 5.5, on: .main, in: .common).autoconnect()
    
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
            .onReceive(timer) { _ in
                guard isVisible, backgroundStyle == .animation, !photos.isEmpty else { return }
                performTransition()
            }
            .task {
                await loadPhotos()
            }
        }
    }
    
    func performTransition() {
        let count = photos.isEmpty ? samplePhotos().count : photos.count
        nextIndex = (currentIndex + 1) % count
        
        withAnimation(.easeIn(duration: 0.5)) {
            showBlur = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.easeInOut(duration: 0.9)) {
                crossfadeProgress = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
                currentIndex = nextIndex
                crossfadeProgress = 0
                showBlur = false
            }
        }
    }
    
    @ViewBuilder
    var backgroundView: some View {
        switch backgroundStyle {
        case .animation:
            CrossfadeBackground(
                photos: photos.isEmpty ? samplePhotos() : photos,
                currentIndex: currentIndex,
                nextIndex: nextIndex,
                crossfadeProgress: crossfadeProgress,
                showBlur: showBlur
            )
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
            }
        } catch { }
    }
    
    func samplePhotos() -> [String] {
        (1...6).map { "https://picsum.photos/900/1600?\($0)" }
    }
}

struct CrossfadeBackground: View {
    let photos: [String]
    let currentIndex: Int
    let nextIndex: Int
    let crossfadeProgress: Double
    let showBlur: Bool
    
    @State private var scale: CGFloat = 1.0
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                
                // Foto corrente
                if currentIndex < photos.count {
                    photoView(url: photos[currentIndex], geo: geo)
                        .scaleEffect(scale)
                        .blur(radius: showBlur ? 18 : 0)
                        .opacity(1.0 - crossfadeProgress)
                        .onAppear {
                            scale = 1.0
                            withAnimation(.easeInOut(duration: 4.8)) {
                                scale = 1.15
                            }
                        }
                }
                
                // Foto successiva (fade in)
                if nextIndex < photos.count && crossfadeProgress > 0 {
                    photoView(url: photos[nextIndex], geo: geo)
                        .opacity(crossfadeProgress)
                }
                
                Color.black.opacity(0.22)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
    
    @ViewBuilder
    func photoView(url: String, geo: GeometryProxy) -> some View {
        AsyncImage(url: URL(string: url)) { phase in
            if case .success(let image) = phase {
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geo.size.width, height: geo.size.height)
            } else {
                Color.black
            }
        }
    }
}
