import Combine
import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private var hostingController: UIHostingController<KeyboardPanelView>?
    private let viewModel = KeyboardViewModel()

    override func viewDidLoad() {
        super.viewDidLoad()

        viewModel.hasFullAccess = hasFullAccess
        viewModel.reloadItems()

        let rootView = KeyboardPanelView(
            viewModel: viewModel,
            onInsertText: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
            },
            onBackspace: { [weak self] in
                self?.textDocumentProxy.deleteBackward()
            },
            onNextKeyboard: { [weak self] in
                self?.advanceToNextInputMode()
            }
        )

        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.heightAnchor.constraint(equalToConstant: 292)
        ])

        hostingController = host
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.hasFullAccess = hasFullAccess
        viewModel.reloadItems()
    }
}

@MainActor
final class KeyboardViewModel: ObservableObject {
    @Published var items: [ClipItem] = []
    @Published var selectedFilter: ClipFilter = .all
    @Published var hasFullAccess: Bool = false
    @Published var statusBanner: String?

    var filteredItems: [ClipItem] {
        let base = items.filter { item in
            switch selectedFilter {
            case .all: return true
            case .pinned: return item.isPinned
            case .image: return item.category == .image
            case .link: return item.category == .link
            case .phone: return item.category == .phone
            case .code: return item.category == .code
            case .text: return item.category == .text
            }
        }
        return base.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            return lhs.createdAt > rhs.createdAt
        }
    }

    func reloadItems() {
        items = SharedClipStorage.loadItems()
    }

    func captureClipboardNow() {
        guard hasFullAccess else {
            showBanner("Hãy bật 'Cho phép truy cập đầy đủ' trong Cài đặt → Bàn phím → ClipVault.")
            return
        }
        if let saved = SharedClipStorage.captureFromPasteboard() {
            reloadItems()
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showBanner("Đã lưu: \(saved.title)")
        } else {
            showBanner("Bộ nhớ tạm trống hoặc chưa cho phép dán.")
        }
    }

    func copyImageForPaste(_ item: ClipItem) {
        guard hasFullAccess else {
            showBanner("Cần bật 'Cho phép truy cập đầy đủ' để copy ảnh.")
            return
        }
        if let img = SharedClipStorage.loadImage(for: item) {
            UIPasteboard.general.image = img
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showBanner("Đã copy ảnh — Chạm vào ô chat bấm Dán!")
        }
    }

    func showBanner(_ message: String) {
        statusBanner = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            if self?.statusBanner == message {
                self?.statusBanner = nil
            }
        }
    }
}

private struct KeyboardPanelView: View {
    @ObservedObject var viewModel: KeyboardViewModel
    let onInsertText: (String) -> Void
    let onBackspace: () -> Void
    let onNextKeyboard: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ClipFilter.allCases) { filter in
                            let selected = viewModel.selectedFilter == filter
                            Button {
                                viewModel.selectedFilter = filter
                            } label: {
                                Text(filter.title)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(selected ? .white : Color.white.opacity(0.72))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(selected ? VaultTheme.blue : VaultTheme.cardDark)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                Button {
                    viewModel.captureClipboardNow()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "plus.circle.fill")
                        Text("Lưu")
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(VaultTheme.emerald)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            if let banner = viewModel.statusBanner {
                Text(banner)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(VaultTheme.emerald.opacity(0.9))
                    .clipShape(Capsule())
            } else if !viewModel.hasFullAccess {
                Text("Bật 'Cho phép truy cập đầy đủ' trong Cài đặt → Bàn phím → ClipVault để đồng bộ dữ liệu.")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(VaultTheme.amber)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
            }

            if viewModel.filteredItems.isEmpty {
                Spacer()
                Text("Chưa có nội dung trong nhóm này.\nBấm \"+ Lưu\" hoặc thêm mẫu trong app ClipVault.")
                    .font(.system(size: 12))
                    .foregroundColor(Color.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(viewModel.filteredItems) { item in
                            Button {
                                if item.isImage {
                                    viewModel.copyImageForPaste(item)
                                } else {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    onInsertText(item.textContent)
                                    viewModel.showBanner("Đã dán: \(item.title)")
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 4) {
                                        Image(systemName: item.category.iconName)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(item.category.badgeColor)
                                        Text(item.title)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        Spacer(minLength: 2)
                                        if item.isPinned {
                                            Image(systemName: "pin.fill")
                                                .font(.system(size: 9))
                                                .foregroundColor(VaultTheme.amber)
                                        }
                                    }

                                    if item.isImage, let img = SharedClipStorage.loadImage(for: item) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(height: 44)
                                            .frame(maxWidth: .infinity)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    } else {
                                        Text(item.textContent)
                                            .font(.system(size: 11.5))
                                            .foregroundColor(Color.white.opacity(0.75))
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                                .padding(9)
                                .frame(minHeight: 74, alignment: .topLeading)
                                .background(VaultTheme.cardDark)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                }
            }

            HStack(spacing: 8) {
                Button(action: onNextKeyboard) {
                    Image(systemName: "globe")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 46, height: 36)
                        .background(VaultTheme.surfaceDark)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Button {
                    viewModel.reloadItems()
                    viewModel.showBanner("Đã làm mới danh sách.")
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 40, height: 36)
                        .background(VaultTheme.surfaceDark)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Button {
                    onInsertText(" ")
                } label: {
                    Text("Dấu cách")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(VaultTheme.cardDark)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Button {
                    onInsertText("\n")
                } label: {
                    Image(systemName: "return")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 48, height: 36)
                        .background(VaultTheme.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onBackspace()
                } label: {
                    Image(systemName: "delete.left.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 46, height: 36)
                        .background(VaultTheme.surfaceDark)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
        }
        .background(VaultTheme.bgDark)
    }
}
