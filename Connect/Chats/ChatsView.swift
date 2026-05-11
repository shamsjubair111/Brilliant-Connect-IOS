// MARK: - ChatsView.swift
// Connect/Chats/ChatsView.swift
// Mirrors: layout_chat.xml + ChatsFragment.kt + item_chatlog.xml

import SwiftUI
import Combine

// ─────────────────────────────────────────────
// MARK: ChatModel  (mirrors ChatModel.kt)
// ─────────────────────────────────────────────
struct ChatModel: Identifiable {
    let id:            String   // chatId
    let name:          String
    let profileUrl:    String?
    let lastMessage:   String?
    let lastMessageTime: Date
    let unreadCount:   Int
    let isMuted:       Bool
    let isPinned:      Bool
    let phoneNumber:   String?
    let isOnline:      Bool
}

// ─────────────────────────────────────────────
// MARK: ChatsViewModel
// Mirrors: ChatViewModel — observes Room DB chat_list
// ─────────────────────────────────────────────
@MainActor
final class ChatsViewModel: ObservableObject {
    @Published var chats: [ChatModel] = []
    @Published var showUnreadOnly = false

    var totalUnread: Int { chats.reduce(0) { $0 + $1.unreadCount } }

    var displayed: [ChatModel] {
        let base = showUnreadOnly ? chats.filter { $0.unreadCount > 0 } : chats
        // Pinned first, then by time
        return base.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return $0.lastMessageTime > $1.lastMessageTime
        }
    }

    // Called by XMPP service when a message arrives
    func upsertChat(_ chat: ChatModel) {
        if let idx = chats.firstIndex(where: { $0.id == chat.id }) {
            chats[idx] = chat
        } else {
            chats.insert(chat, at: 0)
        }
    }
}

// ─────────────────────────────────────────────
// MARK: ChatsView
// Mirrors: layout_chat.xml
//  - Filter row: "All Chats" | "Unread N"
//  - RecyclerView of chat rows
//  - Empty state: "Start a Conversation"
//  - Floating add-chat FAB (bottom-right)
// ─────────────────────────────────────────────
struct ChatsView: View {
    @StateObject private var viewModel = ChatsViewModel()
    @State private var showAddChat = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.white.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Filter row — mirrors tv_all_chat + ll_unread ──
                filterRow
                    .frame(height: 36)

                Divider()

                // ── Content ──
                if viewModel.displayed.isEmpty {
                    Spacer()
                    emptyState
                    Spacer()
                } else {
                    chatList
                }
            }

            // ── FAB — mirrors iv_add_chat circle_blue_bg bottom|end ──
            Button { showAddChat = true } label: {
                ZStack {
                    Circle()
                        .fill(Color.blue5d)
                        .frame(width: 46, height: 46)
                    Image(systemName: "plus.message.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                }
            }
            .padding(16)
            .shadow(color: Color.black.opacity(0.2), radius: 6, y: 3)
        }
        .sheet(isPresented: $showAddChat) {
            AddChatSheet()
        }
    }

    // ── Filter row ──
    private var filterRow: some View {
        HStack(spacing: 8) {
            // "All Chats" pill
            Button { viewModel.showUnreadOnly = false } label: {
                Text("All Chats")
                    .font(.system(size: 12))
                    .foregroundColor(viewModel.showUnreadOnly ? .blue8a : .white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(viewModel.showUnreadOnly ? Color.whiteF8 : Color.blue5d)
                    .clipShape(Capsule())
            }

            // "Unread" pill with badge
            Button { viewModel.showUnreadOnly = true } label: {
                HStack(spacing: 4) {
                    Text("Unread")
                        .font(.system(size: 12))
                        .foregroundColor(viewModel.showUnreadOnly ? .white : .blue8a)

                    if viewModel.totalUnread > 0 {
                        Text("\(viewModel.totalUnread)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(viewModel.showUnreadOnly ? .blue5d : .white)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(viewModel.showUnreadOnly ? Color.blueEd : Color.blue5d)
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(viewModel.showUnreadOnly ? Color.blue5d : Color.whiteF8)
                .clipShape(Capsule())
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .animation(.easeInOut(duration: 0.15), value: viewModel.showUnreadOnly)
    }

    // ── Empty state — mirrors ll_no_data ──
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 46))
                .foregroundColor(.blueEd)
                .padding(.bottom, 8)
            Text("Start a Conversation")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.black2d)
            Text("Tap the '+' button to message a friend")
                .font(.system(size: 12))
                .foregroundColor(.blue8a)
        }
    }

    // ── Chat list ──
    private var chatList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.displayed) { chat in
                    ChatRow(chat: chat)
                    Divider().padding(.leading, 60)
                }
            }
            .padding(.bottom, 80)
        }
    }
}

// ─────────────────────────────────────────────
// MARK: ChatRow
// Mirrors: item_chatlog.xml
//  profile+online dot | name+lastMsg | time+mute+pin+unread
// ─────────────────────────────────────────────
struct ChatRow: View {
    let chat: ChatModel

    private var timeStr: String {
        let cal = Calendar.current
        if cal.isDateInToday(chat.lastMessageTime) {
            let fmt = DateFormatter()
            fmt.dateFormat = "h:mm a"
            return fmt.string(from: chat.lastMessageTime)
        }
        let fmt = DateFormatter()
        fmt.dateFormat = "MMM d"
        return fmt.string(from: chat.lastMessageTime)
    }

    var body: some View {
        HStack(spacing: 0) {
            // Profile + online dot — mirrors FrameLayout with iv_profile + iv_profile_status
            ZStack(alignment: .bottomTrailing) {
                ContactAvatar(name: chat.name, photoData: nil)
                    .frame(width: 36, height: 36)
                if chat.isOnline {
                    Circle()
                        .fill(Color(hex: "#4caf50"))
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)

            // Name + last message
            VStack(alignment: .leading, spacing: 2) {
                Text(chat.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.black2d)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    // Seen tick — mirrors iv_seen_status (only for sent messages)
                    if chat.unreadCount == 0 {
                        Image(systemName: "checkmark.message")
                            .font(.system(size: 10))
                            .foregroundColor(.blue8a)
                    }
                    Text(chat.lastMessage ?? "")
                        .font(.system(size: 10))
                        .foregroundColor(.blue8a)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right side: time + mute + pin + unread badge
            VStack(alignment: .trailing, spacing: 4) {
                Text(timeStr)
                    .font(.system(size: 10))
                    .foregroundColor(.blue8a)

                HStack(spacing: 2) {
                    if chat.isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.blue8a)
                    }
                    if chat.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.blue8a)
                    }
                    if chat.unreadCount > 0 {
                        Text("\(chat.unreadCount)")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 12, minHeight: 12)
                            .background(Color.blue5d)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.trailing, 16)
        }
        .frame(maxWidth: .infinity)
    }
}

// ─────────────────────────────────────────────
// MARK: AddChatSheet  (placeholder — wire to AddChatActivity equivalent)
// ─────────────────────────────────────────────
struct AddChatSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Text("New Chat")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.black2d)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .foregroundColor(.blue8a)
                        .padding(8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            Image(systemName: "person.badge.plus")
                .font(.system(size: 56))
                .foregroundColor(.blueEd)

            Text("Select a contact to start chatting")
                .font(.system(size: 14))
                .foregroundColor(.blue97)

            Spacer()
        }
    }
}

#Preview { ChatsView() }
