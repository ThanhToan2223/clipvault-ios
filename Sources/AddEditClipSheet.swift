import SwiftUI
import UIKit

struct AddEditClipSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: ClipStore
    let editingItem: ClipItem?

    @State private var title: String = ""
    @State private var textContent: String = ""
    @State private var category: ClipCategory = .text
    @State private var isPinned: Bool = true

    private var isEditing: Bool { editingItem != nil }
    private var isImageItem: Bool { editingItem?.isImage ?? false }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Tên gợi nhớ (Tùy chọn)")) {
                    TextField("Ví dụ: STK Vietcombank, Lời chào khách...", text: $title)
                }

                if !isImageItem {
                    Section(header: Text("Nội dung sao chép")) {
                        TextEditor(text: $textContent)
                            .frame(minHeight: 130)

                        Button {
                            if let pasted = UIPasteboard.general.string, !pasted.isEmpty {
                                textContent = pasted
                                category = ClipCategorizer.categorize(text: pasted)
                            }
                        } label: {
                            Label("Dán nhanh từ Bộ nhớ tạm", systemImage: "doc.on.clipboard")
                        }
                    }

                    Section(header: Text("Phân loại")) {
                        Picker("Nhóm", selection: $category) {
                            ForEach([ClipCategory.text, .code, .phone, .link]) { cat in
                                Label(cat.displayName, systemImage: cat.iconName).tag(cat)
                            }
                        }
                    }
                }

                Section {
                    Toggle("Ghim cố định lên đầu (Không bị xóa khi dọn)", isOn: $isPinned)
                }
            }
            .navigationTitle(isEditing ? "Chỉnh sửa mục" : "Thêm mẫu sao chép")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Hủy") { dismiss() }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Lưu") {
                        saveAndDismiss()
                    }
                    .font(.headline)
                    .disabled(!isImageItem && textContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let item = editingItem {
                    title = item.title
                    textContent = item.textContent
                    category = item.category
                    isPinned = item.isPinned
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func saveAndDismiss() {
        if let item = editingItem {
            store.updateItem(
                id: item.id,
                title: title,
                textContent: textContent,
                category: category,
                isPinned: isPinned
            )
        } else {
            let detected = (category == .text) ? ClipCategorizer.categorize(text: textContent) : category
            store.saveTextClip(
                text: textContent,
                customTitle: title,
                categoryOverride: detected,
                isPinned: isPinned,
                showFeedback: true
            )
        }
        dismiss()
    }
}
