// MARK: - AuthViewModel.swift
// Drop this file into Connect/Auth/ViewModel/

import Foundation
import Combine

// ─────────────────────────────────────────────
// MARK: Resource<T>  — mirrors Android Resource sealed class
// ─────────────────────────────────────────────
enum Resource<T> {
    case idle
    case loading
    case success(T)
    case error(String)
}

// ─────────────────────────────────────────────
// MARK: AuthViewModel
// ─────────────────────────────────────────────
@MainActor
final class AuthViewModel: ObservableObject {

    // Mirrors: otpState: StateFlow<Resource<String>>
    @Published var otpState: Resource<String>         = .idle

    // Mirrors: otpValidateState: StateFlow<Resource<String>>
    @Published var otpValidateState: Resource<String> = .idle

    private let repository = AuthRepository()

    // ─────────────────────────────────────────
    // Mirrors: fun requestOtp(phone, smsCode)
    // ─────────────────────────────────────────
    func requestOTP(phone: String) {
        guard !phone.isEmpty else { return }
        otpState = .loading
        Task {
            do {
                let message = try await repository.requestOTP(phone: phone)
                otpState = .success(message)
            } catch let err as APIError {
                otpState = .error(err.errorDescription ?? "Something went wrong")
            } catch {
                otpState = .error(error.localizedDescription)
            }
        }
    }

    func resetOtpState() {
        otpState = .idle
    }

    // ─────────────────────────────────────────
    // Mirrors: fun verifyOtp(otp)
    // ─────────────────────────────────────────
    func verifyOTP(otp: String) {
        guard !otp.isEmpty else { return }
        otpValidateState = .loading
        Task {
            do {
                let message = try await repository.verifyOTP(otp: otp)
                otpValidateState = .success(message)
            } catch let err as APIError {
                otpValidateState = .error(err.errorDescription ?? "Something went wrong")
            } catch {
                otpValidateState = .error(error.localizedDescription)
            }
        }
    }

    func resetOtpValidateState() {
        otpValidateState = .idle
    }
}
