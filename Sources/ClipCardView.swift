import SwiftUI
import UIKit

struct ClipCardView: View {
    let item: ClipItem
    let isRecentlyCopied: Bool
    let thumbnailImage: UIImage?
    let onCopy: () -> Void
    let onTogglePin: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onPreviewImage: () -> Void

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm • dd/MM"
        return df
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: item.category.iconName)
                        .font(.system(size: 10, weight: .bold))
                    Text(item.category.displayName)
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(item.category.badgeColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(item.category.badgeColor.opacity(0.16))
                .clipShape(Capsule())

                if item.isPinned {
                    HStack(spacing: 3) {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text("Ghim")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(VaultTheme.amber)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(VaultTheme.amber.opacity(0.15))
                    .clipShape(Capsule())
                }

                Spacer()

                if isRecentlyCopied {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Đã copy")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(VaultTheme.emerald)
                } else {
                    Text(Self.dateFormatter.string(from: item.createdAt))
                        .font(.system(size: 11))
                        .foregroundColor(Color.white.opacity(0.45))
                }
            }

            if item.isImage {
                HStack(spacing: 12) {
                    if let uiImg = thumbnailImage {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 78, height: 78)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(VaultTheme.surfaceDark)
                            .frame(width: 78, height: 78)
                            .overlay(
                                Image(systemName: "photo")
                                    .foregroundColor(.gray)
                            )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(2)

                        Text("Chạm vào thẻ để sao chép ảnh ngay")
                            .font(.system(size: 12))
                            .foregroundColor(Color.white.opacity(0.58))
                    }
                    Spacer()
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    if item.title != item.textContent {
                        Text(item.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }

                    Text(item.textContent)
                        .font(.system(size: 13.5))
                        .foregroundColor(Color.white.opacity(0.84))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()
                .background(Color.white.opacity(0.08))

            HStack(spacing: 14) {
                Button(action: onCopy) {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.doc.fill")
                        Text("Copy lại")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(VaultTheme.emerald)
                }

                if item.isImage {
                    Button(action: onPreviewImage) {
                        HStack(spacing: 4) {
                            Image(systemName: "eye.fill")
                            Text("Xem ảnh")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(VaultTheme.cyan)
                    }
                } else if let url = item.detectedURL {
                    Button {
                        UIApplication.shared.open(url, options: [:], completionHandler: nil)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "safari.fill")
                            Text("Mở link")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(VaultTheme.cyan)
                    }
                } else if let phone = item.detectedPhoneDigits, let telURL = URL(string: "tel://\(phone)") {
                    Button {
                        UIApplication.shared.open(telURL, options: [:], completionHandler: nil)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "phone.fill")
                            Text("Gọi")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(VaultTheme.emerald)
                    }
                }

                Spacer()

                Button(action: onTogglePin) {
                    Image(systemName: item.isPinned ? "pin.slash.fill" : "pin")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(item.isPinned ? VaultTheme.amber : Color.white.opacity(0.58))
                        .frame(width: 28, height: 28)
                }

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.65))
                        .frame(width: 28, height: 28)
                }

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(VaultTheme.rose.opacity(0.88))
                        .frame(width: 28, height: 28)
                }
            }
        }
        .padding(14)
        .background(VaultTheme.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    isRecentlyCopied ? VaultTheme.emerald : Color.white.opacity(0.08),
                    lineWidth: isRecentlyCopied ? 1.8 : 1
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onCopy)
    }
}
