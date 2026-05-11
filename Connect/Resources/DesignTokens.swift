// MARK: - DesignTokens.swift
// Drop this file into Connect/Resources/
// Mirrors: res/values/colors.xml + res/values/styles.xml

import SwiftUI

// ─────────────────────────────────────────────
// MARK: Color Palette  (mirrors colors.xml)
// ─────────────────────────────────────────────
extension Color {
    // Titles
    static let black2d  = Color(hex: "#1f252d")   // black_2d — primary title
    static let blue5d   = Color(hex: "#1c3e5d")   // blue_5d  — secondary title / active button BG
    // Subtitles
    static let blue97   = Color(hex: "#6e8597")   // blue_97  — subtitle
    static let blue8a   = Color(hex: "#56758a")   // blue_8a  — subtitle2
    // Hint / placeholder
    static let blueA1   = Color(hex: "#6f8da1")   // blue_a1
    static let whiteF8  = Color(hex: "#f3f7f8")   // white_f8 — hint bg / otp cell bg
    // Inactive button
    static let blueDa   = Color(hex: "#85b2da")   // blue_da  — inactive button text
    static let whiteF6  = Color(hex: "#e0ebf6")   // white_f6 — inactive button bg
    // Misc
    static let blueEd   = Color(hex: "#c4daed")
    static let flagGreen = Color(hex: "#006a4e")
    static let flagRed   = Color(hex: "#f42a41")
    static let whiteEC  = Color(hex: "#e1e8ec")
    static let grayF8   = Color(hex: "#f7f8f8")
    static let grayE6   = Color(hex: "#e6e6e6")

    // Convenience
    static let mainBlue = Color.blue5d
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:  (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:  (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// ─────────────────────────────────────────────
// MARK: Typography helpers
// ─────────────────────────────────────────────
extension Font {
    /// Mirrors: T16b (16sp bold)
    static let t16Bold = Font.system(size: 16, weight: .bold)
    /// Mirrors: T12  (12sp regular)
    static let t12     = Font.system(size: 12, weight: .regular)
    /// Mirrors: T12b (12sp semibold)
    static let t12Bold = Font.system(size: 12, weight: .semibold)
    /// Mirrors: T10  (10sp regular)
    static let t10     = Font.system(size: 10, weight: .regular)
}

// ─────────────────────────────────────────────
// MARK: Shared button style
// ─────────────────────────────────────────────
struct ConnectButtonStyle: ButtonStyle {
    var isActive: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(isActive ? Color.blue5d : Color.whiteF6)
            .foregroundColor(isActive ? .white : Color.blueDa)
            .font(.system(size: 12, weight: .bold))
            .cornerRadius(8)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// ─────────────────────────────────────────────
// MARK: Reusable phone input field
// ─────────────────────────────────────────────
struct PhoneInputField: View {
    @Binding var text: String
    var placeholder: String = "Phone Number"

    var body: some View {
        HStack(spacing: 8) {
            // BD flag emoji + country code — mirrors reuse_input_phone layout
            HStack(spacing: 4) {
                Text("🇧🇩")
                    .font(.system(size: 18))
                Text("+880")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.blue5d)
            }
            .padding(.horizontal, 8)
            .frame(height: 44)
            .background(Color.whiteF8)
            .cornerRadius(8)

            TextField(placeholder, text: $text)
                .keyboardType(.phonePad)
                .font(.system(size: 14))
                .foregroundColor(.black2d)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(Color.whiteF8)
                .cornerRadius(8)
        }
    }
}
