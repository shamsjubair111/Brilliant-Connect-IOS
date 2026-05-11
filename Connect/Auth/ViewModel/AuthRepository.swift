// MARK: - AuthRepository.swift
// Drop this file into Connect/Auth/ViewModel/

import Foundation

final class AuthRepository {

    private let api   = APIService.shared
    private let store = TokenStore.shared

    // ─────────────────────────────────────────
    // MARK: Request OTP
    // ─────────────────────────────────────────
    func requestOTP(phone: String) async throws -> String {
        let formatted = formatBangladeshNumber(phone)
        print("📞 Sending OTP to: \(formatted)")

        let req = OTPRequest(real_number: formatted, sms_code: "")
        let res: OTPResponse = try await api.post(path: "v1/request-login-otp", body: req)

        store.tempToken = res.data.temp_token
        print("🔑 Temp token saved: \(res.data.temp_token)")
        return res.data.message
    }

    // ─────────────────────────────────────────
    // MARK: Verify OTP
    // ─────────────────────────────────────────
    func verifyOTP(otp: String) async throws -> String {
        guard let tempToken = store.tempToken else {
            throw AppError.noTempToken
        }
        print("✅ Verifying OTP: \(otp) with tempToken: \(tempToken)")

        let req = LoginRequest(otp: otp)
        let res: LoginResponse = try await api.post(
            path: "v1/verify-login-otp",
            body: req,
            token: "Bearer \(tempToken)"
        )

        store.accessToken  = res.data.auth_token
        store.refreshToken = res.data.refresh_token
        store.phoneNumber  = res.data.real_number
        store.didNumber    = res.data.did
        store.isLogin      = true

        print("🎉 Login success. Phone: \(res.data.real_number)")
        return res.message
    }

    // ─────────────────────────────────────────
    // MARK: Phone number formatter
    // Matches Android: "+880" + number.replaceFirst("^0", "")
    // Examples:
    //   "01711111111" → "+8801711111111"
    //   "1711111111"  → "+8801711111111"  (adds leading 1 back via 880+1...)
    // ─────────────────────────────────────────
    private func formatBangladeshNumber(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespaces)
                         .filter(\.isNumber)          // digits only

        // Strip leading 0 if present (matches Android regex "^0")
        if cleaned.hasPrefix("0") {
            cleaned = String(cleaned.dropFirst())
        }

        return "+880" + cleaned
    }
}

// ─────────────────────────────────────────────
// MARK: App Errors
// ─────────────────────────────────────────────
enum AppError: LocalizedError {
    case noTempToken
    case invalidPhone

    var errorDescription: String? {
        switch self {
        case .noTempToken:  return "Session expired. Please go back and try again."
        case .invalidPhone: return "Please enter a valid Bangladesh phone number."
        }
    }
}

// ─────────────────────────────────────────────
// MARK: Phone Validation
// Accepts: 01XXXXXXXXX (11 digits) or 1XXXXXXXXX (10 digits)
// ─────────────────────────────────────────────
extension String {
    var isValidBangladeshPhone: Bool {
        let digits = self.filter(\.isNumber)
        if digits.count == 11, digits.hasPrefix("01") { return true }
        if digits.count == 10, digits.hasPrefix("1")  { return true }
        return false
    }
}
