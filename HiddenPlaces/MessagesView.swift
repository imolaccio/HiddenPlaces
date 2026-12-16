import SwiftUI

struct UserMessagesView: View {
    @State private var conversations: [Conversation] = []
    @State private var isLoading = true
    @State private var selectedConversation: Conversation?
    @State private var showDeleteConfirm = false
    @State private var conversationToDelete: Conversation?
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                } else if conversations.isEmpty {
                    ContentUnavailableView("Nessun messaggio", systemImage: "envelope")
                } else {
                    List(conversations) { conv in
                        HStack {
                            Button {
                                Task {
                                    await markAsRead(conv)
                                    selectedConversation = conv
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(conv.otherNickname)
                                                .font(.headline)
                                            Spacer()
                                            if conv.hasUnread {
                                                Circle().fill(.blue).frame(width: 8, height: 8)
                                            }
                                        }
                                        Text(conv.lastMessage)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            
                            Button {
                                conversationToDelete = conv
                                showDeleteConfirm = true
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Messaggi")
            .task { await loadConversations() }
            .sheet(item: $selectedConversation) { conv in
                ChatView(conversation: conv)
            }
            .alert("Cancella chat", isPresented: $showDeleteConfirm) {
                Button("Annulla", role: .cancel) {}
                Button("Cancella", role: .destructive) {
                    if let conv = conversationToDelete {
                        deleteConversation(conv)
                    }
                }
            } message: {
                Text("Una volta cancellata dall'app non sarà più recuperabile, nemmeno dal server.")
            }
        }
    }
    
    func loadConversations() async {
        let serverMessages = (try? await APIClient.shared.fetchMessages()) ?? []
        let localMessages = loadLocalMessages()
        
        // Unisci: server + locali non più sul server
        var all = serverMessages
        let serverIds = Set(serverMessages.map { $0.id })
        for local in localMessages where !serverIds.contains(local.id) {
            all.append(local)
        }
        
        saveLocalMessages(all)
        conversations = groupIntoConversations(all, serverIds: serverIds)
        isLoading = false
    }
    
    func groupIntoConversations(_ messages: [MessageItem], serverIds: Set<Int>) -> [Conversation] {
        let currentId = UserDefaults.standard.integer(forKey: "currentUserId")
        var byOther: [Int: [MessageItem]] = [:]
        
        for msg in messages {
            let otherId = (msg.fromUserId == currentId) ? (msg.toUserId ?? msg.fromUserId) : msg.fromUserId
            byOther[otherId, default: []].append(msg)
        }
        
        return byOther.map { (otherId, msgs) in
            let sorted = msgs.sorted { $0.id > $1.id }
            let otherNick = sorted.first(where: { $0.fromUserId != currentId })?.fromNickname
                ?? sorted.first?.fromNickname
                ?? "Utente"
            return Conversation(
                id: otherId,
                otherUserId: otherId,
                otherNickname: otherNick,
                lastMessage: sorted.first?.message ?? "",
                hasUnread: sorted.contains { $0.isRead == 0 && $0.fromUserId != currentId && serverIds.contains($0.id) },
                messages: sorted,
                serverIds: serverIds
            )
        }.sorted { $0.messages.first?.id ?? 0 > $1.messages.first?.id ?? 0 }
    }
    
    func markAsRead(_ conv: Conversation) async {
        var updated = conversations
        if let idx = updated.firstIndex(where: { $0.id == conv.id }) {
            updated[idx] = Conversation(
                id: conv.id,
                otherUserId: conv.otherUserId,
                otherNickname: conv.otherNickname,
                lastMessage: conv.lastMessage,
                hasUnread: false,
                messages: conv.messages,
                serverIds: conv.serverIds
            )
            conversations = updated
        }
        // Chiama il server
        guard let token = UserDefaults.standard.string(forKey: "authToken") else { return }
        var request = URLRequest(url: URL(string: "https://www.imolaccio.it/sourcedrop/api/mark_as_read.php?token=\(token)")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = "other_user_id=\(conv.otherUserId)".data(using: .utf8)
        _ = try? await URLSession.shared.data(for: request)
    }
    
    func deleteConversation(_ conv: Conversation) {
        conversations.removeAll { $0.id == conv.id }
        var local = loadLocalMessages()
        local.removeAll { $0.fromUserId == conv.otherUserId || ($0.toUserId ?? 0) == conv.otherUserId }
        saveLocalMessages(local)
        
        // Cancella anche sul server
        guard let token = UserDefaults.standard.string(forKey: "authToken") else { return }
        var request = URLRequest(url: URL(string: "https://www.imolaccio.it/sourcedrop/api/delete_conversation.php?token=\(token)")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = "other_user_id=\(conv.otherUserId)".data(using: .utf8)
        Task {
            _ = try? await URLSession.shared.data(for: request)
        }
    }
    
    func loadLocalMessages() -> [MessageItem] {
        guard let data = UserDefaults.standard.data(forKey: "local_messages"),
              let msgs = try? JSONDecoder().decode([MessageItem].self, from: data) else { return [] }
        return msgs
    }
    
    func saveLocalMessages(_ msgs: [MessageItem]) {
        if let data = try? JSONEncoder().encode(msgs) {
            UserDefaults.standard.set(data, forKey: "local_messages")
        }
    }
}

struct Conversation: Identifiable {
    let id: Int
    let otherUserId: Int
    let otherNickname: String
    let lastMessage: String
    let hasUnread: Bool
    let messages: [MessageItem]
    let serverIds: Set<Int>
}

struct ChatView: View {
    let conversation: Conversation
    @State private var reply = ""
    @State private var isSending = false
    @Environment(\.dismiss) private var dismiss
    private let currentUserId = UserDefaults.standard.integer(forKey: "currentUserId")
    
    var body: some View {
        NavigationStack {
            VStack {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(conversation.messages.reversed()) { msg in
                            let onServer = conversation.serverIds.contains(msg.id)
                            let opacity = onServer ? 1.0 : 0.5
                            HStack {
                                if msg.fromUserId != currentUserId {
                                    Spacer()
                                    VStack(alignment: .trailing) {
                                        Text(msg.message)
                                            .padding(10)
                                            .background(Color.blue.opacity(onServer ? 0.2 : 0.1))
                                            .cornerRadius(12)
                                            .opacity(opacity)
                                        if let photoUrl = msg.photoUrl, let url = URL(string: photoUrl) {
                                            AsyncImage(url: url) { image in
                                                image.resizable().aspectRatio(contentMode: .fit)
                                            } placeholder: {
                                                Color.gray
                                            }
                                            .frame(maxWidth: 150, maxHeight: 150)
                                            .cornerRadius(8)
                                            .opacity(opacity)
                                        }
                                    }
                                } else {
                                    VStack(alignment: .leading) {
                                        Text(msg.message)
                                            .padding(10)
                                            .background(Color.gray.opacity(onServer ? 0.2 : 0.1))
                                            .cornerRadius(12)
                                            .opacity(opacity)
                                        if let photoUrl = msg.photoUrl, let url = URL(string: photoUrl) {
                                            AsyncImage(url: url) { image in
                                                image.resizable().aspectRatio(contentMode: .fit)
                                            } placeholder: {
                                                Color.gray
                                            }
                                            .frame(maxWidth: 150, maxHeight: 150)
                                            .cornerRadius(8)
                                            .opacity(opacity)
                                        }
                                    }
                                    Spacer()
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
                
                HStack {
                    TextField("Scrivi...", text: $reply)
                        .textFieldStyle(.roundedBorder)
                    Button("Invia") {
                        Task { await sendReply() }
                    }
                    .disabled(reply.isEmpty || isSending)
                }
                .padding()
            }
            .navigationTitle(conversation.otherNickname)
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
            toUserId: conversation.otherUserId,
            placeId: 0,
            message: reply
        )
        isSending = false
        reply = ""
        dismiss()
    }
}

struct MessageItem: Identifiable, Codable, Hashable {
    let id: Int
    let message: String
    let isRead: Int
    let fromNickname: String
    let fromUserId: Int
    let toUserId: Int?
    let placeId: Int?
    let photoUrl: String?
    
    enum CodingKeys: String, CodingKey {
        case id, message
        case isRead = "is_read"
        case fromNickname = "from_nickname"
        case fromUserId = "from_user_id"
        case toUserId = "to_user_id"
        case placeId = "place_id"
        case photoUrl = "photo_url"
    }
}
