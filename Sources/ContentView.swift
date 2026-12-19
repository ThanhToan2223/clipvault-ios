import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = ClipStore()

    @State private var isShowingAddSheet = false
    @State private var editingItem: ClipItem?
    @State private var previewingItem: ClipItem?
    @State private var isShowingPhotoPicker = false
    @State private var isShowingSettings = false
    @State private var isConfirmingClear = false

    var body: some View {
        ZStack {
            VaultTheme.bgDark
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar
                quickCaptureBar
                searchBar
                categoryFilterBar

                if store.filteredItems.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(store.filteredItems) { item in
                                ClipCardView(
                                    item: item,
                                    isRecentlyCopied: store.recentlyCopiedID == item.id,
                                    thumbnailImage: item.isImage ? store.loadImage(for: item) : nil,
                                    onCopy: { store.copyToClipboard(item) },
                                    onTogglePin: { store.togglePin(item) },
                                    onEdit: { editingItem = item },
                                    onDelete: { store.deleteItem(item) },
                                    onPreviewImage: { previewingItem = item }
                                )
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 8)
                        .padding(.bottom, 26)
                    }
                    .refreshable {
                        store.checkClipboardIfChanged(force: true)
                    }
                }
            }

            if let toast = store.toastMessage {
                VStack {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(VaultTheme.surfaceDark.opacity(0.96))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(VaultTheme.emerald.opacity(0.55), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.45), radius: 10, y: 4)
                        .padding(.top, 10)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.toastMessage)
        .preferredColorScheme(.dark)
        .onAppear {
            store.checkClipboardIfChanged(force: false)
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                store.checkClipboardIfChanged(force: false)
            }
        }
        .sheet(isPresented: $isShowingAddSheet) {
            AddEditClipSheet(store: store, editingItem: nil)
        }
        .sheet(item: $editingItem) { item in
            AddEditClipSheet(store: store, editingItem: item)
        }
        .sheet(item: $previewingItem) { item in
            if let img = store.loadImage(for: item) {
                ImagePreviewSheet(
                    item: item,
                    image: img,
                    onCopyImage: { store.copyToClipboard(item) }
                )
            }
        }
        .sheet(isPresented: $isShowingPhotoPicker) {
            PhotoLibraryPicker { image in
                store.saveImageClip(image: image, title: "Ảnh mẫu đã lưu", isPinned: true, showFeedback: true)
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            settingsSheet
        }
        .alert("Dọn sạch lịch sử tạm?", isPresented: $isConfirmingClear) {
            Button("Hủy", role: .cancel) {}
            Button("Dọn ngay", role: .destructive) {
                store.clearUnpinnedHistory()
            }
        } message: {
            Text("Toàn bộ các mục chưa Ghim sẽ bị xóa. Các mẫu bạn đã Ghim (📌) vẫn được giữ nguyên.")
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ClipVault")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("Chạm 1 cái để sao chép lại và dán ngay")
                    .font(.system(size: 12))
                    .foregroundColor(Color.white.opacity(0.58))
            }

            Spacer()

            Button {
                isConfirmingClear = true
            } label: {
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(VaultTheme.amber)
                    .frame(width: 38, height: 38)
                    .background(VaultTheme.cardDark)
                    .clipShape(Circle())
            }

            Button {
                isShowingSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.85))
                    .frame(width: 38, height: 38)
                    .background(VaultTheme.cardDark)
                    .clipShape(Circle())
            }

            Button {
                isShowingAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(
                        LinearGradient(
                            colors: [VaultTheme.blue, VaultTheme.indigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var quickCaptureBar: some View {
        HStack(spacing: 10) {
            Button {
                store.checkClipboardIfChanged(force: true)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text("Lưu từ Bộ nhớ tạm")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [VaultTheme.blue, VaultTheme.indigo],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }

            Button {
                isShowingPhotoPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Thêm ảnh")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(VaultTheme.cardDark)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)

            TextField("Tìm nhanh nội dung, SĐT, STK, link...", text: $store.searchQuery)
                .font(.system(size: 14))
                .foregroundColor(.white)
                .disableAutocorrection(true)

            if !store.searchQuery.isEmpty {
                Button {
                    store.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(VaultTheme.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ClipFilter.allCases) { filter in
                    let isSelected = store.selectedFilter == filter
                    let cnt = store.count(for: filter)

                    Button {
                        store.selectedFilter = filter
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: filter.iconName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(filter.title)
                                .font(.system(size: 12.5, weight: .semibold))
                            Text("\(cnt)")
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(isSelected ? Color.white.opacity(0.22) : Color.white.opacity(0.08))
                                .clipShape(Capsule())
                        }
                        .foregroundColor(isSelected ? .white : Color.white.opacity(0.75))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(isSelected ? VaultTheme.blue : VaultTheme.cardDark)
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "tray.full.fill")
                .font(.system(size: 46))
                .foregroundColor(Color.white.opacity(0.28))

            Text("Chưa có mục nào trong nhóm này")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Text("Hãy sao chép văn bản hoặc hình ảnh ở bất kỳ app nào rồi mở ClipVault (hoặc bấm \"Lưu từ Bộ nhớ tạm\").")
                .font(.system(size: 13))
                .foregroundColor(Color.white.opacity(0.58))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Spacer()
        }
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section(
                    header: Text("Dán nhanh không cần thoát app"),
                    footer: Text("Kết hợp cả 2 cách: dùng phím Quả cầu 🌐 để chèn chữ trực tiếp vào Zalo/Facebook, hoặc chạm nút bong bóng AssistiveTouch để mở menu chọn nội dung đè lên trên app đang dùng.")
                ) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("1. Bật Bàn phím ClipVault (🌐)", systemImage: "keyboard.fill")
                            .font(.subheadline.bold())
                        Text("Cài đặt iPhone → Cài đặt chung → Bàn phím → Bàn phím → Thêm bàn phím mới → ClipVault → bật \"Cho phép truy cập đầy đủ\".")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 3)

                    VStack(alignment: .leading, spacing: 6) {
                        Label("2. Gắn vào Bong bóng AssistiveTouch", systemImage: "circle.dashed.inset.filled")
                            .font(.subheadline.bold())
                        Text("Cài đặt iPhone → Trợ năng → Cảm ứng → AssistiveTouch → Chạm 1 lần (hoặc 2 lần) → kéo xuống mục Phím tắt chọn \"Dán nhanh ClipVault\" hoặc \"Lưu tạm ClipVault\".")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 3)

                    Button {
                        store.openIPhoneSettings()
                    } label: {
                        Label("Mở Cài đặt ClipVault trên iPhone", systemImage: "gear")
                    }
                }

                Section(
                    header: Text("Tự động lưu bộ nhớ tạm"),
                    footer: Text("Mẹo hay trên iOS 16/17/18: Trong Cài đặt → ClipVault → Dán từ ứng dụng khác → chọn \"Cho phép\" để tự động lưu không hiện bảng hỏi.")
                ) {
                    Toggle("Tự động lưu khi mở app", isOn: Binding(
                        get: { store.autoCaptureOnOpen },
                        set: { store.setAutoCapture($0) }
                    ))
                }

                Section(header: Text("Quản lý dữ liệu")) {
                    HStack {
                        Text("Đồng bộ Bàn phím (App Group)")
                        Spacer()
                        Text(SharedClipStorage.isUsingSharedAppGroup ? "Đang bật" : "Cục bộ")
                            .foregroundColor(SharedClipStorage.isUsingSharedAppGroup ? VaultTheme.emerald : .secondary)
                    }
                    HStack {
                        Text("Tổng số mục đã lưu")
                        Spacer()
                        Text("\(store.items.count)").foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Mục đã Ghim cố định")
                        Spacer()
                        Text("\(store.count(for: .pinned))").foregroundColor(.secondary)
                    }
                    Button(role: .destructive) {
                        isShowingSettings = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            isConfirmingClear = true
                        }
                    } label: {
                        Label("Dọn sạch lịch sử chưa Ghim", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Cài đặt ClipVault")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { isShowingSettings = false }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
