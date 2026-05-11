// MARK: - DashboardView.swift
import SwiftUI

enum DashboardTab: Int, CaseIterable {
    case calls = 0, contacts = 1, chats = 2, drive = 3, services = 4

    var title: String {
        switch self {
        case .calls: return "Calls"; case .contacts: return "Contacts"
        case .chats: return "Chats"; case .drive: return "Drive"; case .services: return "Services"
        }
    }
    var selectedIcon: String {
        switch self {
        case .calls: return "phone.fill"; case .contacts: return "person.2.fill"
        case .chats: return "message.fill"; case .drive: return "square.grid.2x2.fill"
        case .services: return "puzzlepiece.extension.fill"
        }
    }
    var unselectedIcon: String {
        switch self {
        case .calls: return "phone"; case .contacts: return "person.2"
        case .chats: return "message"; case .drive: return "square.grid.2x2"
        case .services: return "puzzlepiece.extension"
        }
    }
}

struct DashboardView: View {
    @State private var selectedTab: DashboardTab = .calls
    @State private var showSearch  = false
    @State private var searchQuery = ""

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().background(Color(hex: "#e6e6e6"))
            tabContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider().background(Color(hex: "#e6e6e6"))
            bottomTabBar
        }
        .background(Color.white)
        .ignoresSafeArea(edges: .bottom)
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            if showSearch {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: "#56758a"))
                    TextField("", text: $searchQuery)
                        .font(.system(size: 10))
                        .foregroundColor(Color(hex: "#1f252d"))
                        .autocorrectionDisabled()
                    if !searchQuery.isEmpty {
                        Button { searchQuery = "" } label: {
                            Image(systemName: "xmark").font(.system(size: 10)).foregroundColor(Color(hex: "#56758a"))
                        }
                    }
                }
                .padding(.horizontal, 8).frame(height: 36)
                .background(Color(hex: "#f7f8f8")).cornerRadius(6)
                .padding(.horizontal, 16).frame(maxWidth: .infinity)

                Button { showSearch = false; searchQuery = "" } label: {
                    Image(systemName: "xmark").font(.system(size: 16))
                        .foregroundColor(Color(hex: "#1c3e5d")).frame(width: 40, height: 40)
                }.padding(.trailing, 16)
            } else {
                Text(selectedTab.title)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(hex: "#1c3e5d"))
                Spacer()
                if selectedTab != .contacts {
                    Button { showSearch = true } label: {
                        Image(systemName: "magnifyingglass").font(.system(size: 18))
                            .foregroundColor(Color(hex: "#1c3e5d")).frame(width: 40, height: 40)
                    }
                }
                Button {} label: {
                    Image(systemName: "line.3.horizontal").font(.system(size: 18))
                        .foregroundColor(Color(hex: "#1c3e5d")).frame(width: 40, height: 40)
                }
            }
        }
        .frame(height: 56)
        .padding(.leading, showSearch ? 0 : 16)
        .background(Color.white)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .calls:    CallsView()
        case .contacts: ContactsView()
        case .chats:    ChatsView()
        case .drive:    DriveView()
        case .services: ServicesView()
        }
    }

    private var bottomTabBar: some View {
        HStack(spacing: 0) {
            ForEach(DashboardTab.allCases, id: \.rawValue) { tab in
                tabItem(tab)
            }
        }
        .frame(height: 60)
        .background(Color.white)
        .padding(.bottom, 8)
    }

    private func tabItem(_ tab: DashboardTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
            if showSearch { showSearch = false; searchQuery = "" }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? tab.selectedIcon : tab.unselectedIcon)
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? Color(hex: "#1c3e5d") : Color(hex: "#56758a"))
                    .frame(width: 20, height: 20)
                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .bold : .regular))
                    .foregroundColor(isSelected ? Color(hex: "#1c3e5d") : Color(hex: "#56758a"))
                    .lineLimit(1)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

#Preview { DashboardView() }
