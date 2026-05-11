// MARK: - CallsView.swift
import SwiftUI
import Combine

enum CallDirection: String {
    case incoming = "INCOMING"
    case outgoing = "OUTGOING"
    case missed   = "MISSED"
}

enum CallMedium: String {
    case voip = "VOIP"
    case sip  = "SIP"
}

struct CallLogItem: Identifiable {
    let id:           Int
    let name:         String
    let phoneNumber:  String
    let photoUrl:     String?
    let direction:    CallDirection
    let medium:       CallMedium
    let callDate:     Date
    let durationSecs: Int
    let isOnBrilliant: Bool
}

@MainActor
final class CallsViewModel: ObservableObject {
    @Published var callLogs: [CallLogItem] = []
    @Published var searchQuery = ""

    var filtered: [CallLogItem] {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else { return callLogs }
        return callLogs.filter {
            $0.name.localizedCaseInsensitiveContains(searchQuery) ||
            $0.phoneNumber.contains(searchQuery)
        }
    }

    func addLog(_ log: CallLogItem) {
        callLogs.insert(log, at: 0)
    }
}

struct CallsView: View {
    @StateObject private var viewModel = CallsViewModel()
    @State private var showDialer = false

    var body: some View {
        // Use a plain ZStack — NOT aligned to bottomTrailing so empty state centers properly
        ZStack {
            Color.white.ignoresSafeArea()

            // ── Empty state — centered, mirrors ll_no_data with gravity=center ──
            if viewModel.filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "phone.badge.plus")
                        .font(.system(size: 46))
                        .foregroundColor(.blueEd)
                        .padding(.bottom, 8)
                    Text("No Recent Calls")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black2d)
                    Text("Make your first call or check back later for\nnew activity")
                        .font(.system(size: 12))
                        .foregroundColor(.blue8a)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 32)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.filtered) { log in
                            CallLogRow(log: log)
                            Divider().padding(.leading, 60)
                        }
                    }
                    .padding(.bottom, 80)
                }
            }

            // ── FAB always bottom-trailing ──
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button { showDialer = true } label: {
                        ZStack {
                            Circle()
                                .fill(Color.blue5d)
                                .frame(width: 46, height: 46)
                            Image(systemName: "phone.fill")
                                .font(.system(size: 18))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(16)
                    .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
                }
            }
        }
        .sheet(isPresented: $showDialer) {
            DialerSheet()
        }
    }
}

struct CallLogRow: View {
    let log: CallLogItem

    var statusText: String {
        let dur = log.durationSecs
        switch log.direction {
        case .missed:   return "Missed"
        case .incoming: return dur > 0 ? "Incoming · \(formatDuration(dur))" : "Incoming"
        case .outgoing: return dur > 0 ? "Outgoing · \(formatDuration(dur))" : "Outgoing"
        }
    }

    var statusColor: Color {
        log.direction == .missed ? Color(hex: "#d94141") : .blue8a
    }

    var statusIcon: String {
        switch log.direction {
        case .missed:   return "arrow.down.left"
        case .incoming: return "arrow.down.left"
        case .outgoing: return "arrow.up.right"
        }
    }

    var statusIconColor: Color {
        switch log.direction {
        case .missed:   return Color(hex: "#d94141")
        case .incoming: return Color(hex: "#2e7d32")
        case .outgoing: return Color(hex: "#1c3e5d")
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ContactAvatar(name: log.name, photoData: nil)
                .frame(width: 36, height: 36)
                .padding(.horizontal, 16)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(log.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.black2d)
                    .lineLimit(1)
                HStack(spacing: 3) {
                    Image(systemName: statusIcon)
                        .font(.system(size: 10))
                        .foregroundColor(statusIconColor)
                    Text(statusText)
                        .font(.system(size: 10))
                        .foregroundColor(statusColor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: {}) {
                Image(systemName: log.medium == .sip ? "phone.arrow.up.right" : "phone")
                    .font(.system(size: 16))
                    .foregroundColor(.blue5d)
                    .frame(width: 36, height: 36)
                    .padding(8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func formatDuration(_ secs: Int) -> String {
        if secs < 60 { return "\(secs)s" }
        return "\(secs/60)m \(secs%60)s"
    }
}

struct DialerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var digits = ""

    let keys: [[String]] = [["1","2","3"],["4","5","6"],["7","8","9"],["*","0","#"]]

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Text("Dialer")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.black2d)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").foregroundColor(.blue8a).padding(8)
                }
            }
            .padding(.horizontal, 16).padding(.top, 16)

            Text(digits.isEmpty ? " " : digits)
                .font(.system(size: 28, weight: .light))
                .foregroundColor(.black2d)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 16)

            VStack(spacing: 16) {
                ForEach(keys, id: \.self) { row in
                    HStack(spacing: 32) {
                        ForEach(row, id: \.self) { key in
                            Button { digits.append(key) } label: {
                                Text(key)
                                    .font(.system(size: 24, weight: .light))
                                    .foregroundColor(.black2d)
                                    .frame(width: 64, height: 64)
                                    .background(Color.whiteF8)
                                    .clipShape(Circle())
                            }
                        }
                    }
                }
            }

            HStack(spacing: 32) {
                Spacer()
                Button(action: {}) {
                    ZStack {
                        Circle().fill(Color.blue5d).frame(width: 64, height: 64)
                        Image(systemName: "phone.fill").font(.system(size: 24)).foregroundColor(.white)
                    }
                }
                Button {
                    if !digits.isEmpty { digits.removeLast() }
                } label: {
                    Image(systemName: "delete.left").font(.system(size: 20)).foregroundColor(.blue8a)
                        .frame(width: 64, height: 64)
                }
            }
            .padding(.horizontal, 48)

            Spacer()
        }
    }
}

#Preview { CallsView() }
