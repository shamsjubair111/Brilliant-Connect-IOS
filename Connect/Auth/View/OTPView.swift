// MARK: - OTPView.swift
import SwiftUI
import Combine

struct OTPView: View {

    let phoneNumber: String
    @EnvironmentObject private var viewModel: AuthViewModel

    @State private var otp                 = ""
    @FocusState private var isFocused: Bool   // ← THIS is what actually controls keyboard
    @State private var errorMsg            = ""
    @State private var showError           = false
    @State private var secondsLeft         = 59
    @State private var showTimer           = true
    @State private var timerJob: AnyCancellable? = nil
    @State private var navigateToDashboard = false

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {

                // Header
                HStack(alignment: .center, spacing: 4) {
                    ZStack {
                        Circle()
                            .fill(Color.whiteF8)
                            .frame(width: 40, height: 40)
                        Image(systemName: "message.fill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 20)
                            .foregroundColor(.blue5d)
                    }
                    .padding(.trailing, 4)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("OTP Verification")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.black2d)
                        Text("OTP Code will be verified automatically")
                            .font(.system(size: 12))
                            .foregroundColor(.blue97)
                    }
                    Spacer()
                }
                .padding(.top, 48)
                .padding(.bottom, 32)

                // OTP boxes + hidden focused TextField
                ZStack {
                    TextField("", text: $otp)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .frame(width: 1, height: 1)
                        .opacity(0.001)
                        .focused($isFocused)           // ← binds focus to @FocusState
                        .onChange(of: otp) { newVal in
                            let filtered = String(newVal.filter(\.isNumber).prefix(6))
                            if filtered != otp { otp = filtered }
                            if filtered.count == 6 { submitOTP(filtered) }
                        }

                    HStack(spacing: 6) {
                        ForEach(0..<6, id: \.self) { idx in
                            otpCell(index: idx)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { isFocused = true }  // ← tap anywhere → focus
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 12)

                // Resend row
                if showTimer {
                    HStack(spacing: 0) {
                        Text("Resend code in ")
                            .font(.system(size: 12))
                            .foregroundColor(.blue97)
                        Text(timerText)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.blue5d)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    Button("Resend now") { onResendTapped() }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.blue5d)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                if showError {
                    Text(errorMsg)
                        .font(.system(size: 10))
                        .foregroundColor(Color(hex: "#d94141"))
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 8)
                }

                Spacer()
            }
            .padding(.horizontal, 16)

            if case .loading = viewModel.otpValidateState {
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
        .navigationBarBackButtonHidden(false)
        .onAppear {
            startTimer()
            // Auto-open keyboard when screen appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                isFocused = true
            }
        }
        .onDisappear { timerJob?.cancel() }
        .onReceive(viewModel.$otpValidateState) { handleVerifyState($0) }
        .fullScreenCover(isPresented: $navigateToDashboard) {
            DashboardView()
        }
    }

    private func otpCell(index: Int) -> some View {
        let digits    = Array(otp)
        let char      = index < digits.count ? String(digits[index]) : ""
        let isCurrent = index == otp.count && otp.count < 6

        return ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.whiteF8)
                .frame(width: 44, height: 48)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isCurrent ? Color.blue5d : Color.clear, lineWidth: 1.5)
                )
            Text(char)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.black2d)
        }
    }

    private var timerText: String {
        String(format: "%02d:%02d", secondsLeft / 60, secondsLeft % 60)
    }

    private func startTimer() {
        secondsLeft = 59; showTimer = true
        timerJob?.cancel()
        timerJob = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                if secondsLeft > 0 { secondsLeft -= 1 }
                else { timerJob?.cancel(); showTimer = false }
            }
    }

    private func onResendTapped() {
        viewModel.requestOTP(phone: phoneNumber)
        otp = ""
        startTimer()
    }

    private func submitOTP(_ code: String) {
        showError = false
        viewModel.verifyOTP(otp: code)
    }

    private func handleVerifyState(_ state: Resource<String>) {
        switch state {
        case .success(let msg):
            print("✅ \(msg)")
            viewModel.resetOtpValidateState()
            navigateToDashboard = true
        case .error(let msg):
            errorMsg = msg; showError = true; otp = ""
            viewModel.resetOtpValidateState()
        default: break
        }
    }
}

struct DashboardPlaceholder: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.blue5d)
            Text("Login Successful!")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.black2d)
            Text("Dashboard coming soon…")
                .font(.system(size: 12))
                .foregroundColor(.blue97)
        }
    }
}

#Preview {
    NavigationStack {
        OTPView(phoneNumber: "01700000000")
            .environmentObject(AuthViewModel())
    }
}
