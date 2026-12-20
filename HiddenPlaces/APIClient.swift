import Foundation

class APIClient {
    static let shared = APIClient()
    private let baseURL = "https://www.imolaccio.it/sourcedrop/api/"
    

    private func detailedErrorAllowed() -> Bool {
        let role = UserDefaults.standard.string(forKey: "userRole") ?? "user"
        return role == "admin" || role == "moderator"
    }
    
    private func friendlyError(_ serverMessage: String, status: Int) -> NSError {
        if detailedErrorAllowed() {
            return NSError(domain: "API", code: status, userInfo: [NSLocalizedDescriptionKey: serverMessage])
        } else {
            return NSError(domain: "API", code: status, userInfo: [NSLocalizedDescriptionKey: "Operazione non riuscita. Riprova più tardi."])
        }
    }

    private func authToken() -> String? {
        UserDefaults.standard.string(forKey: "authToken")
    }
    
    private func authorizedRequest(url: URL, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token = authToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            // Fallback: alcuni hosting rimuovono l'header Authorization
            if method == "GET" {
                var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                var items = components?.queryItems ?? []
                items.append(URLQueryItem(name: "token", value: token))
                components?.queryItems = items
                if let newUrl = components?.url {
                    request.url = newUrl
                }
            }
        }
        return request
    }
    
    struct LoginResult {
        let userId: Int
        let nickname: String
        let token: String?
        let expiresAt: Int?
        let role: String?
    }
    
    func registerOrLogin(externalId: String, provider: String, nickname: String?) async throws -> LoginResult {
        let url = URL(string: baseURL + "register_or_login.php")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = [
            "external_id": externalId,
            "provider": provider,
            "nickname": nickname ?? ""
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let userId = json["user_id"] as? Int,
              let nick = json["nickname"] as? String else {
            throw NSError(domain: "Login", code: 1, userInfo: [NSLocalizedDescriptionKey: "Risposta server non valida"])
        }
        
        return LoginResult(
            userId: userId,
            nickname: nick,
            token: json["token"] as? String,
            expiresAt: json["expires_at"] as? Int,
            role: json["role"] as? String
        )
    }
    
    func checkSession() async -> Bool {
        let url = URL(string: baseURL + "check_session.php")!
        var request = authorizedRequest(url: url)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 401 {
                return false
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let valid = json["valid"] as? Bool {
                return valid
            }
            return false
        } catch {
            return false
        }
    }
    
    private func handleResponse(_ data: Data, _ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            DispatchQueue.main.async {
                AuthManager.shared.logout()
            }
            throw NSError(domain: "Auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "Sessione scaduta. Effettua di nuovo il login."])
        }
    }
    
    func registerDevice(token: String) async throws {
        guard let authToken = authToken() else { return }
        
        var components = URLComponents(string: baseURL + "register_device.php")!
        components.queryItems = [URLQueryItem(name: "token", value: authToken)]
        
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let body = "device_token=\(token)&token=\(authToken)"
        request.httpBody = body.data(using: .utf8)
        
        let (_, _) = try await URLSession.shared.data(for: request)
    }
    
    func fetchCategories() async throws -> [Category] {
        let url = URL(string: baseURL + "categories.php")!
        let request = authorizedRequest(url: url)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode([Category].self, from: data)
    }
    
    func fetchPlaces(categoryId: Int? = nil) async throws -> [Place] {
        var components = URLComponents(string: baseURL + "places_with_ads.php")!
        if let categoryId {
            components.queryItems = [URLQueryItem(name: "category_id", value: "\(categoryId)")]
        }
        let request = authorizedRequest(url: components.url!)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode([Place].self, from: data)
    }
    
    func fetchPhotos() async throws -> [PhotoItem] {
        let url = URL(string: baseURL + "place_photos.php")!
        let request = authorizedRequest(url: url)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode([PhotoItem].self, from: data)
    }
    
    func addPlace(name: String, description: String, history: String?, categoryId: Int, latitude: Double, longitude: Double) async throws -> Int {
        let url = URL(string: baseURL + "add_place.php")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "name": name,
            "description": description,
            "history": history ?? "",
            "category_id": categoryId,
            "latitude": latitude,
            "longitude": longitude
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let result = try JSONDecoder().decode([String: Int].self, from: data)
        return result["id"] ?? 0
    }
    
    func uploadPhoto(placeId: Int, imageData: Data, fileExtension: String = "jpg") async throws -> String {
        let base64 = imageData.base64EncodedString()
        let encodedBase64 = base64
            .replacingOccurrences(of: "+", with: "%2B")
            .replacingOccurrences(of: "/", with: "%2F")
            .replacingOccurrences(of: "=", with: "%3D")
        
        guard let token = authToken() else {
            throw NSError(domain: "Upload", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante in app. Fai di nuovo il login."])
        }
        
        var request = URLRequest(url: URL(string: baseURL + "upload_photo.php")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        // Token sia nel body che come header
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let bodyString = "place_id=\(placeId)&photo_base64=\(encodedBase64)&extension=\(fileExtension)&token=\(token)"
        request.httpBody = bodyString.data(using: .utf8)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        // Mostra sempre l'errore del server se presente
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            let serverMsg: String
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let error = json["error"] as? String {
                serverMsg = error
            } else {
                serverMsg = String(data: data, encoding: .utf8) ?? "Errore sconosciuto"
            }
            throw friendlyError(serverMsg, status: http.statusCode)
        }
        
        try handleResponse(data, response)
        
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let error = json["error"] as? String {
                throw friendlyError(error, status: 2)
            }
            if let success = json["success"] as? Bool, success {
                return json["filename"] as? String ?? "ok"
            }
        }
        throw friendlyError("Errore upload", status: 3)
    }
    
    func requestCategory(name: String, reason: String) async throws {
        let url = URL(string: baseURL + "request_category.php")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = ["name": name, "reason": reason]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (_, _) = try await URLSession.shared.data(for: request)
    }
    
    func updateProfile(nickname: String, instagram: String, facebook: String, twitter: String, website: String) async throws {
        guard let token = authToken() else {
            throw NSError(domain: "Profile", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante. Fai di nuovo il login."])
        }
        
        var components = URLComponents(string: baseURL + "update_profile.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let body: [String: String] = [
            "nickname": nickname,
            "instagram": instagram,
            "facebook": facebook,
            "twitter": twitter,
            "website": website,
            "token": token
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? String {
            throw friendlyError(error, status: 1)
        }
    }
    
    func updateNickname(_ nickname: String) async throws {
        let url = URL(string: baseURL + "update_nickname.php")!
        var request = authorizedRequest(url: url, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = ["nickname": nickname]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? String {
            throw friendlyError(error, status: 1)
        }
    }
    
    func deleteAccount() async throws {
        guard let token = authToken() else {
            throw NSError(domain: "Auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "Nessun token"])
        }
        
        var components = URLComponents(string: baseURL + "delete_account.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let text = String(data: data, encoding: .utf8) ?? "Errore"
            throw friendlyError(text, status: http.statusCode)
        }
    }
    
    func deletePhoto(photoId: Int) async throws {
        guard let token = authToken() else {
            throw NSError(domain: "DeletePhoto", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante"])
        }
        
        var components = URLComponents(string: baseURL + "delete_photo.php")!
        components.queryItems = [
            URLQueryItem(name: "photo_id", value: "\(photoId)"),
            URLQueryItem(name: "token", value: token)
        ]
        
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let text = String(data: data, encoding: .utf8) ?? "Errore"
            throw friendlyError(text, status: http.statusCode)
        }
    }
    
    func fetchPlacePhotos(placeId: Int) async throws -> [PhotoGroup] {
        let url = URL(string: baseURL + "place_photos.php?place_id=\(placeId)&group=1")!
        let request = authorizedRequest(url: url)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode([PhotoGroup].self, from: data)
    }
    



    func fetchUserGalleryTree(userId: Int) async throws -> [UserGalleryCategory] {
        let url = URL(string: baseURL + "get_user_gallery_tree.php?user_id=\(userId)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([UserGalleryCategory].self, from: data)
    }

    func fetchUserGalleries(userId: Int) async throws -> [UserGallery] {
        let url = URL(string: baseURL + "get_user_galleries.php?user_id=\(userId)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([UserGallery].self, from: data)
    }

    func fetchUserPlaces(userId: Int) async throws -> [Place] {
        let url = URL(string: baseURL + "get_user_places.php?user_id=\(userId)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([Place].self, from: data)
    }

    func fetchMessages() async throws -> [MessageItem] {
        guard let token = authToken() else { return [] }
        
        var components = URLComponents(string: baseURL + "get_messages.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        
        let (data, response) = try await URLSession.shared.data(from: components.url!)
        try handleResponse(data, response)
        
        return try JSONDecoder().decode([MessageItem].self, from: data)
    }
    
    func sendMessage(toUserId: Int, placeId: Int, message: String, photoUrl: String? = nil) async throws {
        guard let token = authToken() else {
            throw NSError(domain: "Message", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante"])
        }
        
        var components = URLComponents(string: baseURL + "send_message.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let encodedMessage = message.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        let encodedToken = token.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        
        var bodyString = "to_user_id=\(toUserId)&place_id=\(placeId)&message=\(encodedMessage)&token=\(encodedToken)"
        if let photo = photoUrl {
            bodyString += "&photo_url=\(photo.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
        }
        request.httpBody = bodyString.data(using: .utf8)
        
        print("Invio POST a: \(request.url?.absoluteString ?? "")")
        print("Body: \(bodyString)")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("Status: \(httpResponse.statusCode)")
        }
        if let responseString = String(data: data, encoding: .utf8) {
            print("Risposta: [\(responseString)]")
        }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? String {
            throw friendlyError(error, status: 1)
        }
    }
    
    func report(type: String, targetId: Int, reason: String, details: String = "") async throws {
        let url = URL(string: baseURL + "report.php")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "type": type,
            "target_id": targetId,
            "reason": reason,
            "details": details
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        if let text = String(data: data, encoding: .utf8), text.contains("error") {
            throw friendlyError(text, status: 1)
        }
    }

    func fetchPendingPhotos(page: Int = 0, limit: Int = 20) async throws -> [PendingPhoto] {
        var components = URLComponents(string: baseURL + "admin_pending_photos.php")!
        components.queryItems = [
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        let request = authorizedRequest(url: components.url!)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode([PendingPhoto].self, from: data)
    }
    
    func moderatePhoto(id: Int, action: String) async throws {
        var components = URLComponents(string: baseURL + "moderate.php")!
        components.queryItems = [URLQueryItem(name: "token", value: authToken() ?? "")]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "photo_id=\(id)&action=\(action)"
        request.httpBody = body.data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
    }

    // MARK: - Ratings & Comments
    
    func getRating(targetType: String, targetId: Int) async throws -> RatingInfo {
        var components = URLComponents(string: baseURL + "get_rating.php")!
        components.queryItems = [
            URLQueryItem(name: "target_type", value: targetType),
            URLQueryItem(name: "target_id", value: "\(targetId)"),
            URLQueryItem(name: "token", value: authToken() ?? "")
        ]
        let request = URLRequest(url: components.url!)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode(RatingInfo.self, from: data)
    }
    
    func rate(targetType: String, targetId: Int, stars: Int) async throws {
        guard let token = authToken() else {
            throw NSError(domain: "Rate", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante"])
        }
        var components = URLComponents(string: baseURL + "rate.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "target_type=\(targetType)&target_id=\(targetId)&stars=\(stars)&token=\(token)"
        request.httpBody = body.data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
    }
    
    func getComments(targetType: String, targetId: Int) async throws -> [Comment] {
        var components = URLComponents(string: baseURL + "get_comments.php")!
        components.queryItems = [
            URLQueryItem(name: "target_type", value: targetType),
            URLQueryItem(name: "target_id", value: "\(targetId)")
        ]
        let request = URLRequest(url: components.url!)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
        return try JSONDecoder().decode([Comment].self, from: data)
    }
    
    func addComment(targetType: String, targetId: Int, text: String) async throws {
        guard let token = authToken() else {
            throw NSError(domain: "Comment", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante"])
        }
        var components = URLComponents(string: baseURL + "add_comment.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "target_type=\(targetType)&target_id=\(targetId)&text=\(text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")&token=\(token)"
        request.httpBody = body.data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
    }
    
    func deleteComment(id: Int) async throws {
        guard let token = authToken() else {
            throw NSError(domain: "Comment", code: 401, userInfo: [NSLocalizedDescriptionKey: "Token mancante"])
        }
        var components = URLComponents(string: baseURL + "delete_comment.php")!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "id=\(id)&token=\(token)"
        request.httpBody = body.data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(data, response)
    }

}
