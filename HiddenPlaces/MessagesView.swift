import SwiftUI

struct UserMessagesView: View {
    @State private var messages: [MessageItem] = []
    @State private var isLoading = true
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                } else if messages.isEmpty {
                    ContentUnavailableView("Nessun messaggio", systemImage: "envelope")
                } else {
                    List(messages) { msg in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(msg.fromNickname)
                                    .font(.headline)
                                Spacer()
                                if msg.isRead == 0 {
                                    Circle().fill(.blue).frame(width: 8, height: 8)
                                }
                            }
                            Text(msg.message)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Messaggi")
            .task {
                await loadMessages()
            }
        }
    }
    
    func loadMessages() async {
        messages = (try? await APIClient.shared.fetchMessages()) ?? []
        isLoading = false
    }
}

struct MessageItem: Identifiable, Codable {
    let id: Int
    let message: String
    let isRead: Int
    let fromNickname: String
    let placeId: Int?
    
    enum CodingKeys: String, CodingKey {
        case id, message
        case isRead = "is_read"
        case fromNickname = "from_nickname"
        case placeId = "place_id"
    }
}
