// MARK: - APIService.swift
// Drop this file into Connect/Network/

import Foundation

// ─────────────────────────────────────────────
// MARK: Server Info  (mirrors ServerInfo.kt)
// ─────────────────────────────────────────────
enum ServerInfo {
    static let baseURL    = "https://brilliant-auth-dev.arafinahmed.com/api/"
    static let xToken     = "fDR2erjFScyR_Fo8TMUJb5:APA91bHVFABjixxQlRoLfDkj7wMEa8g-o8SdlRf859uwANyA6FCXbbgorir5emd_3jXWkcSCi1kSi6r9QA_RuaUXe49-g0Hixv6MV62GNikUeZ1hrv_zkeo"
}

// ─────────────────────────────────────────────
// MARK: Request / Response Models
// ─────────────────────────────────────────────
struct OTPRequest: Encodable {
    let real_number: String
    let sms_code: String
}

struct OTPResponse: Decodable {
    struct OTPData: Decodable {
        let temp_token: String
        let message: String
    }
    let data: OTPData
}

struct LoginRequest: Encodable {
    let otp: String
}

struct LoginResponse: Decodable {
    struct LoginData: Decodable {
        let auth_token:    String
        let refresh_token: String
        let real_number:   String
        let did:           String?
    }
    let data:    LoginData
    let message: String
}

// ─────────────────────────────────────────────
// MARK: API Error
// ─────────────────────────────────────────────
struct APIError: Decodable, Error, LocalizedError {
    struct FieldError: Decodable {
        let field:    String
        let messages: [String]
    }
    struct SystemError: Decodable {
        let message: String
    }
    struct ErrorBody: Decodable {
        let field_errors:  [FieldError]?
        let system_errors: [SystemError]?
    }

    let message: String?
    let error:   ErrorBody?

    var errorDescription: String? {
        if let sys = error?.system_errors?.first { return sys.message }
        if let msg = message, !msg.isEmpty        { return msg }
        return "Something went wrong"
    }
}

// ─────────────────────────────────────────────
// MARK: Token Store (UserDefaults)
// ─────────────────────────────────────────────
final class TokenStore {
    static let shared = TokenStore()
    private init() {}

    var tempToken: String? {
        get { UserDefaults.standard.string(forKey: "temp_token") }
        set { UserDefaults.standard.set(newValue, forKey: "temp_token") }
    }
    var accessToken: String? {
        get { UserDefaults.standard.string(forKey: "access_token") }
        set { UserDefaults.standard.set(newValue, forKey: "access_token") }
    }
    var refreshToken: String? {
        get { UserDefaults.standard.string(forKey: "refresh_token") }
        set { UserDefaults.standard.set(newValue, forKey: "refresh_token") }
    }
    var phoneNumber: String? {
        get { UserDefaults.standard.string(forKey: "phone_number") }
        set { UserDefaults.standard.set(newValue, forKey: "phone_number") }
    }
    var didNumber: String? {
        get { UserDefaults.standard.string(forKey: "did_number") }
        set { UserDefaults.standard.set(newValue, forKey: "did_number") }
    }
    var chatPass: String? {
        get { UserDefaults.standard.string(forKey: "chat_pass") }
        set { UserDefaults.standard.set(newValue, forKey: "chat_pass") }
    }
    var isLogin: Bool {
        get { UserDefaults.standard.bool(forKey: "is_login") }
        set { UserDefaults.standard.set(newValue, forKey: "is_login") }
    }
}

// ─────────────────────────────────────────────
// MARK: HTTP Client
// ─────────────────────────────────────────────
final class APIService {
    static let shared = APIService()
    private init() {}

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    // MARK: POST
    func post<Req: Encodable, Res: Decodable>(
        path: String,
        body: Req,
        token: String? = nil
    ) async throws -> Res {
        let req = try buildRequest(path: path, body: body, token: token)
        return try await execute(req)
    }

    // MARK: GET
    func get<Res: Decodable>(
        path: String,
        token: String? = nil,
        queryItems: [URLQueryItem] = []
    ) async throws -> Res {
        var comps = URLComponents(string: ServerInfo.baseURL + path)!
        if !queryItems.isEmpty { comps.queryItems = queryItems }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(ServerInfo.xToken, forHTTPHeaderField: "X-Token")
        if let t = token {
            req.setValue(t, forHTTPHeaderField: "Authorization")
        }
        return try await execute(req)
    }

    // MARK: Build request
    private func buildRequest<Req: Encodable>(
        path: String,
        body: Req,
        token: String?
    ) throws -> URLRequest {
        let url = URL(string: ServerInfo.baseURL + path)!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // X-Token header — required by server on every request (mirrors HeaderInterceptor)
        req.setValue(ServerInfo.xToken, forHTTPHeaderField: "X-Token")
        // Auth token — sent raw without "Bearer " prefix (mirrors Android HeaderInterceptor)
        if let t = token {
            req.setValue(t, forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try encoder.encode(body)

        if let bodyData = req.httpBody,
           let bodyStr = String(data: bodyData, encoding: .utf8) {
            print("📤 POST /\(path) → \(bodyStr)")
        }

        return req
    }

    // MARK: Execute
    private func execute<Res: Decodable>(_ request: URLRequest) async throws -> Res {
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        let rawStr = String(data: data, encoding: .utf8) ?? "(unreadable)"
        print("📥 HTTP \(http.statusCode) ← \(rawStr)")

        guard (200..<300).contains(http.statusCode) else {
            if let apiErr = try? decoder.decode(APIError.self, from: data) {
                throw apiErr
            }
            throw URLError(.badServerResponse)
        }

        do {
            return try decoder.decode(Res.self, from: data)
        } catch {
            print("❌ Decode error: \(error)")
            throw error
        }
    }
}
