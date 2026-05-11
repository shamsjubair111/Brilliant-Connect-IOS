// MARK: - ContactsView.swift
import SwiftUI
import Contacts
import Combine

struct AppContact: Identifiable, Equatable {
    let id:          String
    let name:        String
    let phoneNumber: String
    let photoData:   Data?
    var isOnBrilliant: Bool = false
}

struct SyncContactsRequest: Encodable {
    let contacts: [ContactRequest]
}
struct ContactRequest: Encodable {
    let original_number: String
    let exists:          Bool
    let profile_url:     String?
    let full_name:       String?
}
struct SyncContactsResponse: Decodable {
    struct SyncData: Decodable {
        let contacts: [ContactResponse]?
    }
    struct ContactResponse: Decodable {
        let real_number:     String?
        let original_number: String?
        let exists:          Bool?
        let profile_url:     String?
        let full_name:       String?
    }
    let data:    SyncData?
    let message: String?
}

@MainActor
final class ContactsViewModel: ObservableObject {
    @Published var contacts:     [AppContact] = []
    @Published var isLoading:    Bool         = false
    @Published var errorMessage: String?      = nil

    private let store = CNContactStore()

    func syncContacts() {
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let deviceContacts = try await fetchDeviceContacts()
                contacts = deviceContacts
                isLoading = false
                await syncWithServer(deviceContacts)
            } catch {
                isLoading = false
                errorMessage = error.localizedDescription
            }
        }
    }

    func requestPermissionAndFetch() {
        Task {
            let status = CNContactStore.authorizationStatus(for: .contacts)
            if status == .notDetermined {
                let granted = try? await store.requestAccess(for: .contacts)
                if granted == true { syncContacts() }
            } else if status == .authorized {
                syncContacts()
            } else {
                errorMessage = "Contacts permission denied. Please enable it in Settings."
            }
        }
    }

    private func fetchDeviceContacts() async throws -> [AppContact] {
        return try await Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return [] }
            let keys: [CNKeyDescriptor] = [
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor,
                CNContactThumbnailImageDataKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            request.sortOrder = .givenName
            var seen   = Set<String>()
            var result = [AppContact]()
            try self.store.enumerateContacts(with: request) { cn, _ in
                let name = [cn.givenName, cn.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                for phone in cn.phoneNumbers {
                    let raw     = phone.value.stringValue
                    let cleaned = raw.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
                    guard !cleaned.isEmpty, !seen.contains(cleaned) else { continue }
                    seen.insert(cleaned)
                    result.append(AppContact(
                        id:        cleaned,
                        name:      name.isEmpty ? "Unknown" : name,
                        phoneNumber: raw,
                        photoData: cn.thumbnailImageData
                    ))
                }
            }
            return result.sorted { $0.name.lowercased() < $1.name.lowercased() }
        }.value
    }

    private func syncWithServer(_ deviceContacts: [AppContact]) async {
        guard let token = TokenStore.shared.accessToken else { return }
        let body = SyncContactsRequest(contacts: deviceContacts.map {
            ContactRequest(original_number: $0.id, exists: false, profile_url: nil, full_name: $0.name)
        })
        guard let res = try? await APIService.shared.post(
            path: "v1/sync-phone-contacts", body: body, token: "Bearer \(token)"
        ) as SyncContactsResponse else { return }
        let brilliantNumbers = Set(
            (res.data?.contacts ?? []).filter { $0.exists == true }.compactMap { $0.original_number }
        )
        contacts = contacts.map { c in
            var u = c; u.isOnBrilliant = brilliantNumbers.contains(c.id); return u
        }
    }

    func filtered(by query: String) -> [AppContact] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return contacts }
        return contacts.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.phoneNumber.contains(query)
        }
    }
}

struct ContactsView: View {
    @StateObject private var viewModel = ContactsViewModel()
    @State private var searchQuery     = ""

    var displayed: [AppContact] { viewModel.filtered(by: searchQuery) }

    var sections: [(String, [AppContact])] {
        let grouped = Dictionary(grouping: displayed) { String($0.name.prefix(1)).uppercased() }
        return grouped.keys.sorted().map { ($0, grouped[$0]!) }
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            if viewModel.isLoading && viewModel.contacts.isEmpty {
                loadingView
            } else if let err = viewModel.errorMessage, viewModel.contacts.isEmpty {
                errorView(err)
            } else {
                contactsList
            }
        }
        .onAppear { viewModel.requestPermissionAndFetch() }
    }

    private var contactsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {

                // Header actions
                headerActions.padding(.bottom, 8)

                // Search bar
                searchBar

                // No results
                if displayed.isEmpty && !searchQuery.isEmpty {
                    Text("No contacts found")
                        .font(.system(size: 12))
                        .foregroundColor(.blue97)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 40)
                }

                // Contact rows grouped alphabetically
                ForEach(sections, id: \.0) { letter, contacts in
                    Text(letter)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.blue8a)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 2)
                    ForEach(contacts) { contact in
                        ContactRow(contact: contact)
                        Divider().padding(.leading, 60)
                    }
                }
            }
        }
        .refreshable { viewModel.syncContacts() }
    }

    private var headerActions: some View {
        VStack(spacing: 0) {
            Button(action: {}) {
                HStack(spacing: 0) {
                    Image(systemName: "person.crop.rectangle")
                        .font(.system(size: 16)).foregroundColor(.blue8a)
                        .frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("New Contact").font(.system(size: 12, weight: .semibold)).foregroundColor(.black2d)
                        Text("Add a new contact to your list").font(.system(size: 10)).foregroundColor(.blue8a)
                    }
                    Spacer()
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 16)).foregroundColor(.blue8a)
                        .frame(width: 36, height: 36)
                }
                .padding(.horizontal, 8).padding(.vertical, 10)
            }.buttonStyle(.plain)

            Button(action: {}) {
                HStack(spacing: 0) {
                    Image(systemName: "person.2")
                        .font(.system(size: 16)).foregroundColor(.blue8a)
                        .frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("New Group").font(.system(size: 12, weight: .semibold)).foregroundColor(.black2d)
                        Text("Create a group to connect with multiple people").font(.system(size: 10)).foregroundColor(.blue8a)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8).padding(.vertical, 10)
            }.buttonStyle(.plain)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundColor(.blue8a)
            TextField("Search contact", text: $searchQuery)
                .font(.system(size: 10)).foregroundColor(.black2d).autocorrectionDisabled()
            if !searchQuery.isEmpty {
                Button { searchQuery = "" } label: {
                    Image(systemName: "xmark").font(.system(size: 10)).foregroundColor(.blue8a)
                }
            }
        }
        .padding(.horizontal, 8).frame(height: 36)
        .background(Color.grayF8).cornerRadius(6)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(Color.white)
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .blue5d)).scaleEffect(1.4)
            Text("Loading contacts…").font(.system(size: 12)).foregroundColor(.blue97)
        }
    }

    private func errorView(_ msg: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.circle.badge.exclamationmark").font(.system(size: 48)).foregroundColor(.blueEd)
            Text(msg).font(.system(size: 12)).foregroundColor(.blue97).multilineTextAlignment(.center).padding(.horizontal, 32)
            Button("Retry") { viewModel.requestPermissionAndFetch() }
                .font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                .padding(.horizontal, 24).padding(.vertical, 10)
                .background(Color.blue5d).cornerRadius(8)
        }
    }
}

struct ContactRow: View {
    let contact: AppContact
    var body: some View {
        HStack(spacing: 0) {
            ContactAvatar(name: contact.name, photoData: contact.photoData)
                .frame(width: 36, height: 36).padding(.horizontal, 16).padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.name).font(.system(size: 12, weight: .semibold)).foregroundColor(.black2d).lineLimit(1)
                Text(contact.phoneNumber).font(.system(size: 10)).foregroundColor(.blue8a).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
            if contact.isOnBrilliant {
                Button(action: {}) {
                    Image(systemName: "video").font(.system(size: 16)).foregroundColor(.blue5d)
                        .frame(width: 36, height: 36).padding(8)
                }
            }
            Button(action: {}) {
                Image(systemName: "phone").font(.system(size: 16)).foregroundColor(.blue5d)
                    .frame(width: 36, height: 36).padding(8)
            }
        }
        .frame(maxWidth: .infinity).contentShape(Rectangle())
    }
}

struct ContactAvatar: View {
    let name:      String
    let photoData: Data?

    private var initials: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 { return String(parts[0].prefix(1)) + String(parts[1].prefix(1)) }
        return String(name.prefix(2)).uppercased()
    }
    private var bgColor: Color {
        let colors: [Color] = [
            Color(hex: "#1c3e5d"), Color(hex: "#2e7d32"), Color(hex: "#6a1b9a"),
            Color(hex: "#c62828"), Color(hex: "#e65100"), Color(hex: "#00695c"),
            Color(hex: "#1565c0"), Color(hex: "#4527a0")
        ]
        return colors[abs(name.hashValue) % colors.count]
    }
    var body: some View {
        Group {
            if let data = photoData, let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                bgColor.overlay(
                    Text(initials).font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                )
            }
        }
        .frame(width: 36, height: 36).clipShape(Circle())
    }
}

#Preview { ContactsView() }
