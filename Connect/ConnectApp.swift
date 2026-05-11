// MARK: - ConnectApp.swift
// This is the @main entry point of the iOS app.
// Drop this file into Connect/  (the root of your Xcode target)

import SwiftUI

@main
struct ConnectApp: App {

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

// ─────────────────────────────────────────────
// MARK: RootView
// Mirrors: SplashActivity → decides LoginActivity vs DashboardActivity
// ─────────────────────────────────────────────
struct RootView: View {

    @State private var isReady = false

    var body: some View {
        Group {
            if !isReady {
                SplashView()
            } else if TokenStore.shared.isLogin {
                // Already logged in → go straight to Dashboard
                DashboardView()
            } else {
                LoginView()
            }
        }
        .onAppear {
            // Simulate splash delay (1.5s) then route
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation { isReady = true }
            }
        }
    }
}

// ─────────────────────────────────────────────
// MARK: SplashView
// Mirrors: activity_splash.xml + Theme.Brilliant_new.Splash
// ─────────────────────────────────────────────
struct SplashView: View {
    var body: some View {
        ZStack {
            Color.blue5d.ignoresSafeArea()

            VStack(spacing: 12) {
                // App icon placeholder (replace with your actual asset)
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 96, height: 96)
                    .overlay(
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .font(.system(size: 44))
                            .foregroundColor(.white)
                    )

                Text("Connect")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("v0.0.14")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
    }
}

#Preview { RootView() }
