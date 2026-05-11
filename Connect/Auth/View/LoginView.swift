// MARK: - LoginView.swift
// Pixel-perfect match of activity_login.xml + LoginActivity.kt

import SwiftUI

struct LoginView: View {

    @StateObject private var viewModel = AuthViewModel()
    @State private var phoneNumber     = ""
    @State private var errorMessage    = ""
    @State private var showError       = false
    @State private var navigateToOTP   = false

    private var isPhoneValid: Bool { phoneNumber.isValidBangladeshPhone }

    var body: some View {
        NavigationStack {
            ZStack {
                // White background — mirrors App.FrameLayout.Fullscreen
                Color.white.ignoresSafeArea()

                // Vertical padded layout — mirrors App.LinearLayout.VerticalPadded
                VStack(alignment: .leading, spacing: 0) {

                    // ── "Welcome Back" — mirrors tv_title T16b.B_2d ──
                    Text("Welcome Back")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black2d)
                        .padding(.top, 48)

                    // ── Subtitle — mirrors tv_subtitle T12.Bu_97 ──
                    Text("Brilliant Connect need to verify your phone number")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.blue97)
                        .padding(.top, 4)
                        .padding(.bottom, 32)

                    // ── Phone input — mirrors reuse_input_phone.xml ──
                    HStack(spacing: 0) {
                        // BD flag + "BD" label
                        HStack(spacing: 4) {
                            Text("🇧🇩")
                                .font(.system(size: 14))
                            Text("BD")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.black2d)
                        }
                        .padding(.leading, 8)
                        .padding(.trailing, 8)

                        // Divider — mirrors MaterialDivider white_ec
                        Rectangle()
                            .fill(Color.whiteEC)
                            .frame(width: 1)
                            .padding(.vertical, 10)

                        // Phone number input — mirrors EditText
                        TextField("Phone Number", text: $phoneNumber)
                            .keyboardType(.phonePad)
                            .font(.system(size: 12))
                            .foregroundColor(.black2d)
                            .padding(.leading, 8)
                            .padding(.trailing, 8)
                            .onChange(of: phoneNumber) { _ in
                                showError    = false
                                errorMessage = ""
                            }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)                   // Default.Button.Height
                    .background(Color.whiteF8)           // bg_white_f8
                    .cornerRadius(8)

                    // ── Error label — mirrors e_phone_number T10.R_41 ──
                    Text(errorMessage)
                        .font(.system(size: 10))
                        .foregroundColor(Color(hex: "#d94141"))
                        .padding(.top, 4)
                        .opacity(showError ? 1 : 0)      // invisible not gone, mirrors visibility=invisible

                    // ── Continue button — mirrors reuse_button_default ──
                    Button(action: onContinueTapped) {
                        Text("Continue")
                            .font(.system(size: 12, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(isPhoneValid ? Color.blue5d : Color.whiteF6)
                            .foregroundColor(isPhoneValid ? .white : Color.blueDa)
                            .cornerRadius(8)
                    }
                    .padding(.top, 16)
                    .disabled({
                        if case .loading = viewModel.otpState { return true }
                        return false
                    }())
                    .animation(.easeInOut(duration: 0.2), value: isPhoneValid)

                    Spacer()
                }
                .padding(.horizontal, 16)

                // Loading overlay — mirrors LottieAnimationView centered
                if case .loading = viewModel.otpState {
                    Color.black.opacity(0.08).ignoresSafeArea()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .blue5d))
                        .scaleEffect(1.8)
                        .frame(width: 80, height: 80)
                        .background(Color.white)
                        .cornerRadius(16)
                        .shadow(radius: 8)
                }
            }
            .navigationDestination(isPresented: $navigateToOTP) {
                OTPView(phoneNumber: phoneNumber)
                    .environmentObject(viewModel)
            }
            .onReceive(viewModel.$otpState) { handleOtpState($0) }
        }
    }

    private func onContinueTapped() {
        guard isPhoneValid else {
            errorMessage = "Please provide a valid phone number"
            showError    = true
            return
        }
        viewModel.requestOTP(phone: phoneNumber)
    }

    private func handleOtpState(_ state: Resource<String>) {
        switch state {
        case .success(let message):
            print("OTP Sent: \(message)")
            navigateToOTP = true
            viewModel.resetOtpState()
        case .error(let msg):
            errorMessage = msg
            showError    = true
            viewModel.resetOtpState()
        default: break
        }
    }
}

#Preview { LoginView() }
