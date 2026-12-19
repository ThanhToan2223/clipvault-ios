import Combine
import CryptoKit
import Foundation
import UIKit

@MainActor
final class ClipStore: ObservableObject {
    @Published var items: [ClipItem] = []
    @Published var selectedFilter: ClipFilter = .all
    @Published var searchQuery: String = ""
    @Published var autoCaptureOnOpen: Bool = true
    @Published var recentlyCopiedID: UUID?
    @Published var toastMessage: String?

    private var lastHandledChangeCount: Int = -1
    private let autoCaptureKey = "clipvault_autocapture_v1"
    private let seededKey = "clipvault_seeded_v1"

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var dataFileURL: URL {
        documentsURL.appendingPathComponent("clips_v1.json")
    }

    private var imagesDirURL: URL {
        documentsURL.appendingPathComponent("ClipImages", isDirectory: true)
    }

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: autoCaptureKey) != nil {
            autoCaptureOnOpen = defaults.bool(forKey: autoCaptureKey)
        }
        try? FileManager.default.createDirectory(at: imagesDirURL, withIntermediateDirectories: true)
        loadItems()

        if items.isEmpty && !defaults.bool(forKey: seededKey) {
            seedStarterExamples()
            defaults.set(true, forKey: seededKey)
        }
    }

    var filteredItems: [ClipItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let base = items.filter { item in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all: matchesFilter = true
            case .pinned: matchesFilter = item.isPinned
            case .image: matchesFilter = item.category == .image
            case .link: matchesFilter = item.category == .link
            case .phone: matchesFilter = item.category == .phone
            case .code: matchesFilter = item.category == .code
            case .text: matchesFilter = item.category == .text
            }
            guard matchesFilter else { return false }

            if query.isEmpty { return true }
            return item.title.lowercased().contains(query) ||
                item.textContent.lowercased().contains(query) ||
                item.category.displayName.lowercased().contains(query)
        }

        return base.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    func count(for filter: ClipFilter) -> Int {
        switch filter {
        case .all: return items.count
        case .pinned: return items.filter { $0.isPinned }.count
        case .image: return items.filter { $0.category == .image }.count
        case .link: return items.filter { $0.category == .link }.count
        case .phone: return items.filter { $0.category == .phone }.count
        case .code: return items.filter { $0.category == .code }.count
        case .text: return items.filter { $0.category == .text }.count
        }
    }

    func checkClipboardIfChanged(force: Bool = false) {
        let pb = UIPasteboard.general
        if !force {
            guard autoCaptureOnOpen else { return }
            guard pb.changeCount != lastHandledChangeCount else { return }
        }
        lastHandledChangeCount = pb.changeCount

        if pb.hasImages, let image = pb.image {
            saveImageClip(image: image, title: "Ảnh vừa sao chép", isPinned: false, showFeedback: true)
            return
        }

        if pb.hasURLs, let url = pb.url {
            saveTextClip(text: url.absoluteString, customTitle: nil, categoryOverride: .link, isPinned: false, showFeedback: true)
            return
        }

        if pb.hasStrings, let str = pb.string {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                if force { showToast("Bộ nhớ tạm đang trống.") }
                return
            }
            saveTextClip(text: trimmed, customTitle: nil, categoryOverride: nil, isPinned: false, showFeedback: true)
            return
        }

        if force {
            showToast("Không có nội dung mới trong bộ nhớ tạm.")
        }
    }

    func saveTextClip(
        text: String,
        customTitle: String?,
        categoryOverride: ClipCategory?,
        isPinned: Bool,
        showFeedback: Bool = true
    ) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        if let existingIndex = items.firstIndex(where: { !$0.isImage && $0.textContent == cleaned }) {
            var existing = items.remove(at: existingIndex)
            existing.createdAt = Date()
            if let customTitle = customTitle, !customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                existing.title = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if isPinned { existing.isPinned = true }
            items.insert(existing, at: 0)
            persistItems()
            if showFeedback { showToast("Đã đưa mục đã có lên đầu danh sách.") }
            return
        }

        let category = categoryOverride ?? ClipCategorizer.categorize(text: cleaned)
        let titleText: String
        if let customTitle = customTitle, !customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            titleText = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            titleText = ClipCategorizer.defaultTitle(for: cleaned, category: category)
        }

        let newItem = ClipItem(
            title: titleText,
            textContent: cleaned,
            imageFileName: nil,
            imageHash: nil,
            category: category,
            isPinned: isPinned,
            createdAt: Date()
        )
        items.insert(newItem, at: 0)
        persistItems()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        if showFeedback {
            showToast("Đã lưu vào mục \(category.displayName)!")
        }
    }

    func saveImageClip(image: UIImage, title: String, isPinned: Bool, showFeedback: Bool = true) {
        guard let jpegData = image.jpegData(compressionQuality: 0.85) else { return }
        let digest = SHA256.hash(data: jpegData).map { String(format: "%02x", $0) }.joined()

        if let existingIndex = items.firstIndex(where: { $0.imageHash == digest }) {
            var existing = items.remove(at: existingIndex)
            existing.createdAt = Date()
            if isPinned { existing.isPinned = true }
            items.insert(existing, at: 0)
            persistItems()
            if showFeedback { showToast("Ảnh này đã có sẵn — đã đưa lên đầu.") }
            return
        }

        let id = UUID()
        let fileName = "\(id.uuidString).jpg"
        let fileURL = imagesDirURL.appendingPathComponent(fileName)
        do {
            try jpegData.write(to: fileURL)
        } catch {
            return
        }

        let finalTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Ảnh (\(Int(image.size.width))×\(Int(image.size.height)))"
            : title.trimmingCharacters(in: .whitespacesAndNewlines)

        let item = ClipItem(
            id: id,
            title: finalTitle,
            textContent: "Hình ảnh \(Int(image.size.width))×\(Int(image.size.height))",
            imageFileName: fileName,
            imageHash: digest,
            category: .image,
            isPinned: isPinned,
            createdAt: Date()
        )
        items.insert(item, at: 0)
        persistItems()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        if showFeedback {
            showToast("Đã lưu hình ảnh vào Sổ Sao Chép!")
        }
    }

    func copyToClipboard(_ item: ClipItem) {
        let pb = UIPasteboard.general
        if item.isImage, let img = loadImage(for: item) {
            pb.image = img
        } else {
            pb.string = item.textContent
        }
        lastHandledChangeCount = pb.changeCount

        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].copyCount += 1
            persistItems()
        }

        UINotificationFeedbackGenerator().notificationOccurred(.success)
        recentlyCopiedID = item.id
        showToast(item.isImage ? "Đã sao chép ảnh — Sẵn sàng dán!" : "Đã sao chép — Sẵn sàng dán!")

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
            if self?.recentlyCopiedID == item.id {
                self?.recentlyCopiedID = nil
            }
        }
    }

    func togglePin(_ item: ClipItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].isPinned.toggle()
        persistItems()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        showToast(items[idx].isPinned ? "Đã ghim cố định lên đầu." : "Đã bỏ ghim.")
    }

    func updateItem(id: UUID, title: String, textContent: String, category: ClipCategory, isPinned: Bool) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ClipCategorizer.defaultTitle(for: textContent, category: category)
            : title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !items[idx].isImage {
            items[idx].textContent = textContent
            items[idx].category = category
        }
        items[idx].isPinned = isPinned
        persistItems()
        showToast("Đã cập nhật mục sao chép.")
    }

    func deleteItem(_ item: ClipItem) {
        if let fileName = item.imageFileName {
            try? FileManager.default.removeItem(at: imagesDirURL.appendingPathComponent(fileName))
        }
        items.removeAll { $0.id == item.id }
        persistItems()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func clearUnpinnedHistory() {
        let unpinned = items.filter { !$0.isPinned }
        for item in unpinned {
            if let fileName = item.imageFileName {
                try? FileManager.default.removeItem(at: imagesDirURL.appendingPathComponent(fileName))
            }
        }
        items.removeAll { !$0.isPinned }
        persistItems()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showToast("Đã dọn sạch \(unpinned.count) mục tạm (giữ nguyên mục đã Ghim).")
    }

    func setAutoCapture(_ enabled: Bool) {
        autoCaptureOnOpen = enabled
        UserDefaults.standard.set(enabled, forKey: autoCaptureKey)
    }

    func loadImage(for item: ClipItem) -> UIImage? {
        guard let fileName = item.imageFileName else { return nil }
        let url = imagesDirURL.appendingPathComponent(fileName)
        return UIImage(contentsOfFile: url.path)
    }

    func openIPhoneSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            if self?.toastMessage == message {
                self?.toastMessage = nil
            }
        }
    }

    private func loadItems() {
        guard let data = try? Data(contentsOf: dataFileURL),
              let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) else {
            return
        }
        items = decoded
    }

    private func persistItems() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: dataFileURL, options: [.atomic])
        }
    }

    private func seedStarterExamples() {
        items = [
            ClipItem(
                title: "Mẫu tin nhắn tư vấn (bấm Sửa để đổi)",
                textContent: "Dạ chào anh/chị, shop đã nhận được thông tin ạ. Anh/chị cho em xin SĐT hoặc mã máy để bên em kiểm tra nhanh nhé!",
                imageFileName: nil,
                imageHash: nil,
                category: .text,
                isPinned: true,
                createdAt: Date()
            ),
            ClipItem(
                title: "Sinh Store — Tra Cứu Nội Bộ",
                textContent: "https://iphonebaclieu.com/noi_bo/tra_cuu.php",
                imageFileName: nil,
                imageHash: nil,
                category: .link,
                isPinned: true,
                createdAt: Date().addingTimeInterval(-60)
            )
        ]
        persistItems()
    }
}
