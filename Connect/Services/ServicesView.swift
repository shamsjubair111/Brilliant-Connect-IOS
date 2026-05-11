// MARK: - ServicesView.swift
// Connect/Services/ServicesView.swift
// Mirrors: layout_services.xml — "Coming soon" centered text

import SwiftUI

struct ServicesView: View {
    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "puzzlepiece.extension.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.blueEd)
                Text("Coming soon")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.black2d)
            }
        }
    }
}

#Preview { ServicesView() }
