import Foundation
import SwiftUI

enum VaultTheme {
    static let bgDark = Color(red: 11.0 / 255.0, green: 17.0 / 255.0, blue: 30.0 / 255.0)
    static let cardDark = Color(red: 20.0 / 255.0, green: 28.0 / 255.0, blue: 46.0 / 255.0)
    static let surfaceDark = Color(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 66.0 / 255.0)
    static let blue = Color(red: 59.0 / 255.0, green: 130.0 / 255.0, blue: 246.0 / 255.0)
    static let indigo = Color(red: 99.0 / 255.0, green: 102.0 / 255.0, blue: 241.0 / 255.0)
    static let emerald = Color(red: 16.0 / 255.0, green: 185.0 / 255.0, blue: 129.0 / 255.0)
    static let amber = Color(red: 245.0 / 255.0, green: 158.0 / 255.0, blue: 11.0 / 255.0)
    static let rose = Color(red: 244.0 / 255.0, green: 63.0 / 255.0, blue: 94.0 / 255.0)
    static let cyan = Color(red: 6.0 / 255.0, green: 182.0 / 255.0, blue: 212.0 / 255.0)
}

enum ClipCategory: String, CaseIterable, Codable, Identifiable {
    case text = "text"
    case link = "link"
    case phone = "phone"
    case code = "code"
    case image = "image"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .text: return "Văn bản"
        case .link: return "Đường link"
        case .phone: return "SĐT"
        case .code: return "STK / Mã số"
        case .image: return "Hình ảnh"
        }
    }

    var iconName: String {
        switch self {
        case .text: return "doc.text.fill"
        case .link: return "link"
        case .phone: return "phone.fill"
        case .code: return "creditcard.fill"
        case .image: return "photo.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .text: return VaultTheme.blue
        case .link: return VaultTheme.cyan
        case .phone: return VaultTheme.emerald
        case .code: return VaultTheme.amber
        case .image: return VaultTheme.indigo
        }
    }
}

enum ClipFilter: String, CaseIterable, Identifiable {
    case all = "all"
    case pinned = "pinned"
    case image = "image"
    case link = "link"
    case phone = "phone"
    case code = "code"
    case text = "text"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Tất cả"
        case .pinned: return "Đã ghim"
        case .image: return "Hình ảnh"
        case .link: return "Link"
        case .phone: return "SĐT"
        case .code: return "STK / Mã số"
        case .text: return "Văn bản"
        }
    }

    var iconName: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .pinned: return "pin.fill"
        case .image: return "photo.fill"
        case .link: return "link"
        case .phone: return "phone.fill"
        case .code: return "creditcard.fill"
        case .text: return "doc.text.fill"
        }
    }
}

struct ClipItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var textContent: String
    var imageFileName: String?
    var imageHash: String?
    var category: ClipCategory
    var isPinned: Bool
    var createdAt: Date
    var copyCount: Int = 0

    var isImage: Bool {
        category == .image && imageFileName != nil
    }

    var detectedURL: URL? {
        let trimmed = textContent.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            return URL(string: trimmed)
        }
        if category == .link && !trimmed.contains(" ") {
            return URL(string: "https://\(trimmed)")
        }
        return nil
    }

    var detectedPhoneDigits: String? {
        guard category == .phone else { return nil }
        let allowed = CharacterSet(charactersIn: "+0123456789")
        let filtered = String(textContent.unicodeScalars.filter { allowed.contains($0) })
        return filtered.count >= 8 ? filtered : nil
    }
}

enum ClipCategorizer {
    static func categorize(text: String) -> ClipCategory {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("www.") {
            return .link
        }
        if !trimmed.contains(" ") && !trimmed.contains("\n") && trimmed.contains(".") {
            let parts = trimmed.split(separator: ".")
            if parts.count >= 2, let tld = parts.last, (2...6).contains(tld.count), tld.allSatisfy({ $0.isLetter }) {
                return .link
            }
        }

        let digitsOnly = trimmed.filter { $0.isNumber }
        let nonPhoneChars = trimmed.filter { !$0.isNumber && !$0.isWhitespace && $0 != "+" && $0 != "-" && $0 != "." && $0 != "(" && $0 != ")" }
        if nonPhoneChars.isEmpty {
            if (digitsOnly.count == 10 || digitsOnly.count == 11) &&
                (digitsOnly.hasPrefix("0") || digitsOnly.hasPrefix("84") || digitsOnly.hasPrefix("1800") || digitsOnly.hasPrefix("1900")) {
                return .phone
            }
            if (6...22).contains(digitsOnly.count) {
                return .code
            }
        }

        let codeKeywords = [
            "stk", "số tài khoản", "so tai khoan", "vietcombank", "vcb", "mbbank", "mb bank",
            "techcombank", "tcb", "acb", "bidv", "agribank", "sacombank", "tpbank", "vpbank",
            "vietinbank", "momo", "imei", "serial", "otp", "cccd", "cmnd", "chuyển khoản"
        ]
        if digitsOnly.count >= 6 && codeKeywords.contains(where: { lower.contains($0) }) {
            return .code
        }

        return .text
    }

    static func defaultTitle(for text: String, category: ClipCategory) -> String {
        let firstLine = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines)
            .first ?? ""
        if !firstLine.isEmpty {
            return String(firstLine.prefix(40))
        }
        return category.displayName
    }
}
