import Foundation

struct SportsReplyRequest: Encodable {
    let message: String
    let tone: String
}

struct SportsReplyResponse: Decodable {
    let replies: [String]?
    let error: String?
    let model: String?
}

enum AIBackendError: LocalizedError {
    case invalidBaseURL
    case invalidResponse
    case serverMessage(String)
    case emptyReplies

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "Enter your backend URL in the AI Backend section."
        case .invalidResponse:
            return "The AI server returned an unreadable response."
        case .serverMessage(let message):
            return message
        case .emptyReplies:
            return "The AI did not return reply suggestions. Please try again."
        }
    }
}

enum AIBackendClient {
    static func generateSportsReplies(
        message: String,
        tone: String,
        baseURL: String
    ) async throws -> [String] {
        let trimmedBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmedBase),
              let host = components.host else {
            throw AIBackendError.invalidBaseURL
        }
        let isSecureTransport = components.scheme == "https"
            || (components.scheme == "http" && ["localhost", "127.0.0.1"].contains(host))
        guard isSecureTransport else {
            throw AIBackendError.invalidBaseURL
        }

        components.path = components.path
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .isEmpty
            ? "/api/sports/replies"
            : "/" + components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/sports/replies"
        components.query = nil
        components.fragment = nil
        guard let url = components.url else { throw AIBackendError.invalidBaseURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            SportsReplyRequest(message: message, tone: tone)
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AIBackendError.invalidResponse
        }

        let decoded = try? JSONDecoder().decode(SportsReplyResponse.self, from: data)
        guard (200..<300).contains(http.statusCode) else {
            throw AIBackendError.serverMessage(
                decoded?.error ?? "The AI server returned HTTP \(http.statusCode)."
            )
        }
        guard let replies = decoded?.replies, !replies.isEmpty else {
            throw AIBackendError.emptyReplies
        }
        return replies
    }
}
