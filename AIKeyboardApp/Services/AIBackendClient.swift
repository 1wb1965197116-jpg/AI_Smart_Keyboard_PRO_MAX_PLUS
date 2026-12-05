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

struct FlirtMessageRequest: Encodable {
    let message: String
    let tone: String
    let context: String
    let mode: String
    let intensity: Int
}

struct FlirtMessageResponse: Decodable {
    let messages: [String]?
    let error: String?
    let model: String?
}

struct SmartReplyRequest: Encodable {
    let message: String
    let tone: String
    let context: String
    let goal: String
}

struct SmartReplyResponse: Decodable {
    let replies: [String]?
    let error: String?
    let model: String?
}

struct OccasionGreetingRequest: Encodable {
    let occasion: String
    let category: String
    let recipient: String
    let tone: String
    let relationship: String
}

struct OccasionGreetingResponse: Decodable {
    let greetings: [String]?
    let error: String?
    let model: String?
}

struct WritingAssistRequest: Encodable {
    let text: String
    let task: String
    let tone: String
}

struct WritingAssistResponse: Decodable {
    let result: String?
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
            return "The AI did not return message suggestions. Please try again."
        }
    }
}

enum AIBackendClient {
    static func generateSportsReplies(
        message: String,
        tone: String,
        baseURL: String
    ) async throws -> [String] {
        let response: SportsReplyResponse = try await post(
            path: "/api/sports/replies",
            body: SportsReplyRequest(message: message, tone: tone),
            baseURL: baseURL
        )
        guard let replies = response.replies, !replies.isEmpty else {
            throw AIBackendError.serverMessage(response.error ?? AIBackendError.emptyReplies.localizedDescription)
        }
        return replies
    }

    static func generateFlirtMessages(
        message: String,
        tone: String,
        context: String,
        mode: String,
        intensity: Int,
        baseURL: String
    ) async throws -> [String] {
        let response: FlirtMessageResponse = try await post(
            path: "/api/writing/flirt",
            body: FlirtMessageRequest(
                message: message,
                tone: tone,
                context: context,
                mode: mode,
                intensity: intensity
            ),
            baseURL: baseURL
        )
        guard let messages = response.messages, !messages.isEmpty else {
            throw AIBackendError.serverMessage(response.error ?? AIBackendError.emptyReplies.localizedDescription)
        }
        return messages
    }

    static func generateSmartReplies(
        message: String,
        tone: String,
        context: String,
        goal: String,
        baseURL: String
    ) async throws -> [String] {
        let response: SmartReplyResponse = try await post(
            path: "/api/messages/replies",
            body: SmartReplyRequest(message: message, tone: tone, context: context, goal: goal),
            baseURL: baseURL
        )
        guard let replies = response.replies, !replies.isEmpty else {
            throw AIBackendError.serverMessage(response.error ?? AIBackendError.emptyReplies.localizedDescription)
        }
        return replies
    }

    static func generateOccasionGreetings(
        occasion: String,
        category: String,
        recipient: String,
        tone: String,
        relationship: String,
        baseURL: String
    ) async throws -> [String] {
        let response: OccasionGreetingResponse = try await post(
            path: "/api/occasions/greetings",
            body: OccasionGreetingRequest(
                occasion: occasion,
                category: category,
                recipient: recipient,
                tone: tone,
                relationship: relationship
            ),
            baseURL: baseURL
        )
        guard let greetings = response.greetings, !greetings.isEmpty else {
            throw AIBackendError.serverMessage(response.error ?? "The AI returned no greeting suggestions.")
        }
        return greetings
    }

    static func assistWriting(
        text: String,
        task: String,
        tone: String,
        baseURL: String
    ) async throws -> String {
        let response: WritingAssistResponse = try await post(
            path: "/api/writing/assist",
            body: WritingAssistRequest(text: text, task: task, tone: tone),
            baseURL: baseURL
        )
        guard let result = response.result, !result.isEmpty else {
            throw AIBackendError.serverMessage(response.error ?? "The AI returned no writing.")
        }
        return result
    }

    private static func post<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        baseURL: String
    ) async throws -> Response {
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

        let basePath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = basePath.isEmpty ? path : "/" + basePath + path
        components.query = nil
        components.fragment = nil
        guard let url = components.url else { throw AIBackendError.invalidBaseURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AIBackendError.invalidResponse
        }

        let decoded = try? JSONDecoder().decode(Response.self, from: data)
        guard (200..<300).contains(http.statusCode) else {
            if let sports = decoded as? SportsReplyResponse, let error = sports.error {
                throw AIBackendError.serverMessage(error)
            }
            if let flirt = decoded as? FlirtMessageResponse, let error = flirt.error {
                throw AIBackendError.serverMessage(error)
            }
            if let writing = decoded as? WritingAssistResponse, let error = writing.error {
                throw AIBackendError.serverMessage(error)
            }
            if let smart = decoded as? SmartReplyResponse, let error = smart.error {
                throw AIBackendError.serverMessage(error)
            }
            if let greeting = decoded as? OccasionGreetingResponse, let error = greeting.error {
                throw AIBackendError.serverMessage(error)
            }
            throw AIBackendError.serverMessage("The AI server returned HTTP \(http.statusCode).")
        }
        guard let decoded else { throw AIBackendError.invalidResponse }
        return decoded
    }
}
