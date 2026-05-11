// MARK: - DriveView.swift
// Connect/Drive/DriveView.swift

import SwiftUI
import Combine

// ─────────────────────────────────────────────
// MARK: Models
// ─────────────────────────────────────────────
struct DriveFolder: Identifiable, Equatable, Hashable {
    let id:   String
    let name: String
}

struct DriveFile: Identifiable, Equatable {
    let id:   String
    let name: String
    let date: String
    let size: String
}

enum DriveFilter: String, CaseIterable {
    case all      = "All"
    case video    = "Video"
    case image    = "Image"
    case document = "Document"
}

// ─────────────────────────────────────────────
// MARK: API Models
// ─────────────────────────────────────────────
struct GetObjectsResponse: Decodable {
    struct Item: Decodable {
        let id:   String?
        let name: String?
        let type: String?
        let date: String?
        let size: Int?
    }
    struct DriveData: Decodable { let items: [Item]? }
    let data: DriveData?
}

struct StorageInfoResponse: Decodable {
    struct Info: Decodable     { let size: Int? }
    struct InfoData: Decodable { let info: Info? }
    let data: InfoData?
}

struct UserPackageResponse: Decodable {
    struct PkgData: Decodable { let package_size: Int? }
    let data: PkgData?
}

struct CreateFolderRequest: Encodable  { let folder_name: String; let parent_folder_id: String? }
struct CreateFolderResponse: Decodable { let message: String? }
struct DriveDeleteRequest: Encodable   { let id: String }
struct DriveDeleteResponse: Decodable  { let message: String? }

struct RecentFilesResponse: Decodable {
    struct RecentFile: Decodable { let file_id: String?; let name: String?; let date: String?; let size: Int? }
    struct RecentData: Decodable { let files: [RecentFile]? }
    let data: RecentData?
}

// ─────────────────────────────────────────────
// MARK: DriveViewModel
// ─────────────────────────────────────────────
@MainActor
final class DriveViewModel: ObservableObject {
    @Published var folders:     [DriveFolder] = []
    @Published var files:       [DriveFile]   = []
    @Published var recentFiles: [DriveFile]   = []
    @Published var isLoading    = false
    @Published var usedBytes:   Int           = 0
    @Published var totalGB:     Int           = 5

    private let api   = APIService.shared
    private var token: String { "Bearer \(TokenStore.shared.accessToken ?? "")" }

    var storagePercent: Double {
        guard totalGB > 0 else { return 0 }
        return Double(usedBytes) / Double(totalGB * 1_073_741_824)
    }

    var usedLabel: String  { formatSize(usedBytes) }
    var totalLabel: String { "\(totalGB) GB" }

    func filteredFiles(_ filter: DriveFilter) -> [DriveFile] {
        switch filter {
        case .all:      return files
        case .video:    return files.filter { isVideo($0.name) }
        case .image:    return files.filter { isImage($0.name) }
        case .document: return files.filter { isDocument($0.name) }
        }
    }

    func loadRoot() {
        isLoading = true
        Task {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await self.fetchItems(parentId: nil) }
                group.addTask { await self.fetchRecentFiles() }
                group.addTask { await self.fetchStorageInfo() }
            }
            isLoading = false
        }
    }

    func loadFolder(id: String) {
        isLoading = true
        Task {
            await fetchItems(parentId: id)
            isLoading = false
        }
    }

    private func fetchItems(parentId: String?) async {
        let path = parentId != nil
            ? "v1/s3/get-objects?folderPrefix=\(parentId!)"
            : "v1/s3/get-objects"
        guard let res = try? await api.get(path: path, token: token) as GetObjectsResponse else { return }
        let items = res.data?.items ?? []
        folders = items.filter { $0.type == "folder" }.compactMap {
            guard let id = $0.id, let name = $0.name else { return nil }
            return DriveFolder(id: id, name: name)
        }
        files = items.filter { $0.type != "folder" }.compactMap {
            guard let id = $0.id, let name = $0.name else { return nil }
            return DriveFile(id: id, name: name, date: $0.date ?? "", size: formatSize($0.size ?? 0))
        }
    }

    private func fetchRecentFiles() async {
        guard let res = try? await api.get(path: "v1/s3/recent-files", token: token) as RecentFilesResponse else { return }
        recentFiles = (res.data?.files ?? []).compactMap {
            guard let id = $0.file_id, let name = $0.name else { return nil }
            return DriveFile(id: id, name: name, date: $0.date ?? "", size: formatSize($0.size ?? 0))
        }
    }

    private func fetchStorageInfo() async {
        if let res = try? await api.get(path: "v1/s3/storage-info", token: token) as StorageInfoResponse {
            usedBytes = res.data?.info?.size ?? 0
        }
        if let res = try? await api.get(path: "v1/package", token: token) as UserPackageResponse {
            totalGB = res.data?.package_size ?? 5
        }
    }

    func createFolder(name: String, parentId: String?) {
        Task {
            let body = CreateFolderRequest(folder_name: name, parent_folder_id: parentId)
            _ = try? await api.post(path: "v1/s3/create-folder", body: body, token: token) as CreateFolderResponse
            if parentId == nil { loadRoot() } else { loadFolder(id: parentId!) }
        }
    }

    func deleteFolder(id: String, parentId: String?) {
        Task {
            let body = DriveDeleteRequest(id: id)
            _ = try? await api.post(path: "v1/s3/delete-folder", body: body, token: token) as DriveDeleteResponse
            if parentId == nil { loadRoot() } else { loadFolder(id: parentId!) }
        }
    }

    func deleteFile(id: String, parentId: String?) {
        Task {
            let body = DriveDeleteRequest(id: id)
            _ = try? await api.post(path: "v1/s3/delete-object", body: body, token: token) as DriveDeleteResponse
            if parentId == nil { loadRoot() } else { loadFolder(id: parentId!) }
        }
    }

    // ── Helpers ──
    private func formatSize(_ bytes: Int) -> String {
        let kb = Double(bytes) / 1024
        if kb < 1024        { return String(format: "%.1f KB", kb) }
        if kb / 1024 < 1024 { return String(format: "%.1f MB", kb / 1024) }
        return String(format: "%.2f GB", kb / (1024 * 1024))
    }

    private func ext(_ name: String) -> String {
        name.split(separator: ".").last.map(String.init)?.lowercased() ?? ""
    }
    private func isImage(_ n: String)    -> Bool { ["jpg","jpeg","png","gif","webp","heic"].contains(ext(n)) }
    private func isVideo(_ n: String)    -> Bool { ["mp4","mov","avi","mkv","webm"].contains(ext(n)) }
    private func isDocument(_ n: String) -> Bool { ["pdf","doc","docx","xls","xlsx","ppt","pptx","txt","zip"].contains(ext(n)) }
}

// ─────────────────────────────────────────────
// MARK: DriveView
// ─────────────────────────────────────────────
struct DriveView: View {
    @StateObject private var viewModel = DriveViewModel()
    @State private var navigationPath: [DriveFolder] = []
    @State private var showCreateFolder = false
    @State private var newFolderName    = ""

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        storageCard.padding(16)
                        sectionHeader("Folders")
                        foldersGrid(folders: viewModel.folders, parentId: nil)
                        sectionHeader("Recents").padding(.top, 16)
                        recentSection
                        Spacer().frame(height: 80)
                    }
                }
                .refreshable { viewModel.loadRoot() }

                fabButton { showCreateFolder = true }

                if viewModel.isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .blue5d))
                }
            }
            .navigationDestination(for: DriveFolder.self) { folder in
                FolderContentView(folder: folder, viewModel: viewModel)
            }
        }
        .onAppear { viewModel.loadRoot() }
        .alert("New Folder", isPresented: $showCreateFolder) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                guard !newFolderName.isEmpty else { return }
                viewModel.createFolder(name: newFolderName, parentId: nil)
                newFolderName = ""
            }
            Button("Cancel", role: .cancel) { newFolderName = "" }
        }
    }

    private var recentSection: some View {
        Group {
            if viewModel.recentFiles.isEmpty {
                Text("No recent files")
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: "#8a9bae"))
                    .padding(.horizontal, 16)
            } else {
                ForEach(viewModel.recentFiles) { file in
                    FileRow(file: file) { viewModel.deleteFile(id: file.id, parentId: nil) }
                    Divider().padding(.leading, 52)
                }
            }
        }
    }

    private func foldersGrid(folders: [DriveFolder], parentId: String?) -> some View {
        Group {
            if folders.isEmpty {
                Text("No folders yet")
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: "#8a9bae"))
                    .padding(.horizontal, 16)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(folders) { folder in
                        FolderCard(folder: folder)
                            .onTapGesture { navigationPath.append(folder) }
                            .contextMenu {
                                Button("Delete", role: .destructive) {
                                    viewModel.deleteFolder(id: folder.id, parentId: parentId)
                                }
                            }
                    }
                }
                .padding(.horizontal, 12)
            }
        }
    }

    // ── Storage card ──
    private var storageCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.whiteF6, lineWidth: 10)
                    .frame(width: 72, height: 72)
                Circle()
                    .trim(from: 0, to: CGFloat(min(viewModel.storagePercent, 1.0)))
                    .stroke(Color.blue5d, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 72, height: 72)
                Text("\(Int(viewModel.storagePercent * 100))%")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.blue5d)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Drive Capacity")
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: "#8a9bae"))
                HStack(alignment: .bottom, spacing: 4) {
                    Text(viewModel.usedLabel)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.blue5d)
                    Text("/ \(viewModel.totalLabel)")
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: "#8a9bae"))
                        .padding(.bottom, 2)
                }
                Text("\(viewModel.usedLabel) of \(viewModel.totalLabel) used")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#8a9bae"))
            }
            Spacer()
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.06), radius: 4, y: 2)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(.blue5d)
            .padding(.horizontal, 16)
            .padding(.top, 8)
    }
}

// ─────────────────────────────────────────────
// MARK: FolderContentView
// ─────────────────────────────────────────────
struct FolderContentView: View {
    let folder: DriveFolder
    @ObservedObject var viewModel: DriveViewModel
    @State private var activeFilter: DriveFilter = .all
    @State private var showCreateFolder = false
    @State private var newFolderName    = ""

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    filterChips
                    Divider()

                    if !viewModel.folders.isEmpty {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(viewModel.folders) { f in
                                FolderCard(folder: f)
                                    .contextMenu {
                                        Button("Delete", role: .destructive) {
                                            viewModel.deleteFolder(id: f.id, parentId: folder.id)
                                        }
                                    }
                            }
                        }
                        .padding(12)
                    }

                    let filtered = viewModel.filteredFiles(activeFilter)
                    if filtered.isEmpty {
                        Text("No files yet")
                            .font(.system(size: 13))
                            .foregroundColor(Color(hex: "#8a9bae"))
                            .padding(.horizontal, 16).padding(.top, 8)
                    } else {
                        ForEach(filtered) { file in
                            FileRow(file: file) { viewModel.deleteFile(id: file.id, parentId: folder.id) }
                            Divider().padding(.leading, 52)
                        }
                    }
                    Spacer().frame(height: 80)
                }
            }

            fabButton { showCreateFolder = true }
        }
        .navigationTitle(folder.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { viewModel.loadFolder(id: folder.id) }
        .alert("New Folder", isPresented: $showCreateFolder) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                guard !newFolderName.isEmpty else { return }
                viewModel.createFolder(name: newFolderName, parentId: folder.id)
                newFolderName = ""
            }
            Button("Cancel", role: .cancel) { newFolderName = "" }
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(DriveFilter.allCases, id: \.self) { f in
                    Button(f.rawValue) { activeFilter = f }
                        .font(.system(size: 13))
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(activeFilter == f ? Color.blue5d : Color.whiteF6)
                        .foregroundColor(activeFilter == f ? .white : Color.blue5d)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}

// ─────────────────────────────────────────────
// MARK: Shared subviews
// ─────────────────────────────────────────────
struct FolderCard: View {
    let folder: DriveFolder
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder.fill")
                .font(.system(size: 20))
                .foregroundColor(Color(hex: "#f59e0b"))
            Text(folder.name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.black2d)
                .lineLimit(2)
            Spacer()
        }
        .padding(12)
        .background(Color.whiteF8)
        .cornerRadius(10)
    }
}

struct FileRow: View {
    let file:     DriveFile
    let onDelete: () -> Void

    private var icon: String {
        let e = file.name.split(separator: ".").last.map(String.init)?.lowercased() ?? ""
        switch e {
        case "pdf":               return "doc.fill"
        case "jpg","jpeg","png":  return "photo.fill"
        case "mp4","mov":         return "video.fill"
        case "doc","docx":        return "doc.text.fill"
        case "xls","xlsx":        return "tablecells.fill"
        case "zip","rar":         return "archivebox.fill"
        default:                  return "doc.fill"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(.blue5d)
                .frame(width: 36, height: 36)
                .background(Color.whiteF8)
                .cornerRadius(8)
                .padding(.leading, 16)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.black2d)
                    .lineLimit(1)
                Text("\(file.date)  •  \(file.size)")
                    .font(.system(size: 10))
                    .foregroundColor(.blue8a)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Menu {
                Button("Delete", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14))
                    .foregroundColor(.blue8a)
                    .padding(12)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private func fabButton(action: @escaping () -> Void) -> some View {
    Button(action: action) {
        ZStack {
            Circle().fill(Color.blue5d).frame(width: 46, height: 46)
            Image(systemName: "plus").font(.system(size: 20)).foregroundColor(.white)
        }
    }
    .padding(16)
    .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
}

#Preview { DriveView() }
