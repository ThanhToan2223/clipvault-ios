import Foundation
import UIKit

#if canImport(AppIntents)
import AppIntents

@available(iOS 16.0, *)
struct ClipShortcutEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Mục sao chép ClipVault"
    static var defaultQuery = ClipShortcutQuery()

    let id: String
    let title: String
    let subtitle: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(subtitle)"
        )
    }
}

@available(iOS 16.0, *)
struct ClipShortcutQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ClipShortcutEntity] {
        let all = SharedClipStorage.loadItems()
        return all.filter { identifiers.contains($0.id.uuidString) }.map(Self.makeEntity)
    }

    func suggestedEntities() async throws -> [ClipShortcutEntity] {
        let sorted = SharedClipStorage.loadItems().sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            return lhs.createdAt > rhs.createdAt
        }
        return Array(sorted.prefix(25)).map(Self.makeEntity)
    }

    private static func makeEntity(from item: ClipItem) -> ClipShortcutEntity {
        let pinPrefix = item.isPinned ? "📌 " : ""
        let preview = item.isImage ? "[Hình ảnh]" : String(item.textContent.prefix(65))
        return ClipShortcutEntity(
            id: item.id.uuidString,
            title: "\(pinPrefix)\(item.title)",
            subtitle: "\(item.category.displayName) • \(preview)"
        )
    }
}

@available(iOS 16.0, *)
struct QuickCopyClipIntent: AppIntent {
    static var title: LocalizedStringResource = "Chọn & Copy nhanh từ ClipVault"
    static var description = IntentDescription("Mở menu nổi chọn nội dung đã lưu trong ClipVault và sao chép ngay để dán mà không cần thoát app.")
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Nội dung đã lưu",
        requestValueDialog: IntentDialog("Chọn mục ClipVault muốn sao chép để dán:")
    )
    var clip: ClipShortcutEntity

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let items = SharedClipStorage.loadItems()
        guard let matched = items.first(where: { $0.id.uuidString == clip.id }) else {
            return .result(dialog: "Không tìm thấy mục đã chọn.")
        }

        if matched.isImage, let img = SharedClipStorage.loadImage(for: matched) {
            UIPasteboard.general.image = img
            return .result(dialog: "Đã copy ảnh \"\(matched.title)\" — Bấm Dán ngay!")
        } else {
            UIPasteboard.general.string = matched.textContent
            return .result(dialog: "Đã copy \"\(matched.title)\" — Bấm Dán ngay!")
        }
    }
}

@available(iOS 16.0, *)
struct SaveClipboardQuickIntent: AppIntent {
    static var title: LocalizedStringResource = "Lưu nhanh bộ nhớ tạm vào ClipVault"
    static var description = IntentDescription("Lưu ngay văn bản hoặc hình ảnh vừa sao chép vào ClipVault mà không cần mở ứng dụng.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        if let saved = SharedClipStorage.captureFromPasteboard() {
            return .result(dialog: "Đã lưu \"\(saved.title)\" vào \(saved.category.displayName)!")
        }
        return .result(dialog: "Không có nội dung mới trong bộ nhớ tạm.")
    }
}

@available(iOS 16.0, *)
struct ClipVaultAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickCopyClipIntent(),
            phrases: [
                "Dán nhanh từ \(.applicationName)",
                "Chọn nội dung trong \(.applicationName)"
            ],
            shortTitle: "Dán nhanh ClipVault",
            systemImageName: "doc.on.clipboard.fill"
        )
        AppShortcut(
            intent: SaveClipboardQuickIntent(),
            phrases: [
                "Lưu bộ nhớ tạm vào \(.applicationName)"
            ],
            shortTitle: "Lưu tạm ClipVault",
            systemImageName: "tray.and.arrow.down.fill"
        )
    }
}
#endif
