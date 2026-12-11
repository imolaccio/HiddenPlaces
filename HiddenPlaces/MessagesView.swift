import SwiftUI

struct UserMessagesView: View {
    @State private var messages: [MessageItem] = []
    @State private var isLoading = true
    @State private var selectedMessage: MessageItem?
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                } else if messages.isEmpty {
                    ContentUnavailableView("Nessun messaggio", systemImage: "envelope")
                } else {
                    List(messages) { msg in
                        Button {
                            print("Apro messaggio: \(msg.id)")
                            selectedMessage = msg
                        } label: {
                            HStack {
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
                                if let photoUrl = msg.photoUrl, let url = URL(string: photoUrl) {
                                    AsyncImage(url: url) { image in
                                        image.resizable().aspectRatio(contentMode: .fill)
                                    } placeholder: {
                                        Color.gray.opacity(0.3)
                                    }
                                    .frame(width: 50, height: 50)
                                    .cornerRadius(6)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Messaggi")
            .task { await loadMessages() }
            .sheet(item: $selectedMessage) { msg in
                MessageDetailView(message: msg)
            }
        }
    }
    
    func loadMessages() async {
        // debug removed
        messages = (try? await APIClient.shared.fetchMessages()) ?? []
        print("Messaggi ricevuti: \(messages.count)")
        isLoading = false
    }
}

struct MessageDetailView: View {
    let message: MessageItem
    @State private var reply = ""
    @State private var isSending = false
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let photoUrl = message.photoUrl, let url = URL(string: photoUrl) {
                    Button {
                        // Apre la foto a schermo intero
                    } label: {
                        AsyncImage(url: url) { image in
                            image.resizable().aspectRatio(contentMode: .fit)
                        } placeholder: {
                            ProgressView()
                        }
                        .frame(maxHeight: 200)
                        .cornerRadius(8)
                    }
                }
                
                Text(message.message)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(8)
                
                TextField("Rispondi...", text: $reply, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(.roundedBorder)
                
                Button("Invia risposta") {
                    Task { await sendReply() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(reply.isEmpty || isSending)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Da \(message.fromNickname)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi") { dismiss() }
                }
            }
        }
    }
    
    func sendReply() async {
        isSending = true
        try? await APIClient.shared.sendMessage(
            toUserId: message.fromUserId,
            placeId: message.placeId ?? 0,
            message: reply
        )
        isSending = false
        dismiss()
    }
}

struct MessageItem: Identifiable, Codable, Hashable {
    let id: Int
    let message: String
    let isRead: Int
    let fromNickname: String
    let fromUserId: Int
    let placeId: Int?
    let photoUrl: String?
    
    enum CodingKeys: String, CodingKey {
        case id, message
        case isRead = "is_read"
        case fromNickname = "from_nickname"
        case fromUserId = "from_user_id"
        case placeId = "place_id"
        case photoUrl = "photo_url"
    }
}
