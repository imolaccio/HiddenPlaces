import SwiftUI

struct StarRatingView: View {
    let targetType: String
    let targetId: Int
    @State private var rating: RatingInfo?
    @State private var isLoading = true
    
    var body: some View {
        HStack(spacing: 4) {
            if isLoading {
                ProgressView().scaleEffect(0.7)
            } else if let rating {
                ForEach(1...5, id: \.self) { star in
                    Image(systemName: star <= Int(rating.average.rounded()) ? "star.fill" : "star")
                        .foregroundStyle(.yellow)
                        .font(.caption)
                }
                Text(String(format: "%.1f", rating.average))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("(\(rating.count))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            await load()
        }
    }
    
    func load() async {
        rating = try? await APIClient.shared.getRating(targetType: targetType, targetId: targetId)
        isLoading = false
    }
}

struct InteractiveStarRating: View {
    let targetType: String
    let targetId: Int
    @State private var rating: RatingInfo?
    @State private var isLoading = true
    
    var body: some View {
        HStack(spacing: 6) {
            if isLoading {
                ProgressView().scaleEffect(0.8)
            } else if let rating {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        Task { await vote(star) }
                    } label: {
                        Image(systemName: star <= (rating.userStars ?? 0) ? "star.fill" : "star")
                            .foregroundStyle(.yellow)
                    }
                    .buttonStyle(.plain)
                }
                Text(String(format: "%.1f", rating.average))
                    .font(.subheadline)
                Text("(\(rating.count))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .task { await load() }
    }
    
    func load() async {
        rating = try? await APIClient.shared.getRating(targetType: targetType, targetId: targetId)
        isLoading = false
    }
    
    func vote(_ stars: Int) async {
        try? await APIClient.shared.rate(targetType: targetType, targetId: targetId, stars: stars)
        await load()
    }
}

struct CommentsSection: View {
    let targetType: String
    let targetId: Int
    @State private var comments: [Comment] = []
    @State private var newText = ""
    @State private var isLoading = true
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Commenti")
                .font(.headline)
            
            if isLoading {
                ProgressView()
            } else if comments.isEmpty {
                Text("Nessun commento")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(comments) { comment in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(comment.nickname ?? "Utente")
                                .font(.subheadline.bold())
                            Spacer()
                            InteractiveStarRating(targetType: "comment", targetId: comment.id)
                                .scaleEffect(0.85)
                        }
                        Text(comment.text)
                            .font(.body)
                        if let date = comment.createdAt {
                            Text(date)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    Divider()
                }
            }
            
            HStack {
                TextField("Scrivi un commento...", text: $newText)
                    .textFieldStyle(.roundedBorder)
                Button("Invia") {
                    Task { await send() }
                }
                .disabled(newText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .task { await load() }
    }
    
    func load() async {
        comments = (try? await APIClient.shared.getComments(targetType: targetType, targetId: targetId)) ?? []
        isLoading = false
    }
    
    func send() async {
        let text = newText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        try? await APIClient.shared.addComment(targetType: targetType, targetId: targetId, text: text)
        newText = ""
        await load()
    }
}
