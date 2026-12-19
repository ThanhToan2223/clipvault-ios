import CryptoKit
import Foundation
import UIKit

enum SharedClipStorage {
    static let defaultAppGroupID = "group.com.thanhtoan.clipvault"

    static var containerDirectoryURL: URL {
        let fm = FileManager.default
        let currentBundleID = Bundle.main.bundleIdentifier ?? "com.thanhtoan.clipvault"
        let mainBundleID: String
        if currentBundleID.hasSuffix(".keyboard") {
            mainBundleID = String(currentBundleID.dropLast(".keyboard".count))
        } else {
            mainBundleID = currentBundleID
        }

        let candidates = [
            "group.\(mainBundleID)",
            defaultAppGroupID
        ]

        for groupID in candidates {
            if let url = fm.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
                return url
            }
        }

        return fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var isUsingSharedAppGroup: Bool {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return containerDirectoryURL.path != docs.path
    }

    static var dataFileURL: URL {
        containerDirectoryURL.appendingPathComponent("clips_v1.json")
    }

    static var imagesDirURL: URL {
        let dir = containerDirectoryURL.appendingPathComponent("ClipImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func loadItems() -> [ClipItem] {
        if let data = try? Data(contentsOf: dataFileURL),
           let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) {
            return decoded
        }
        let legacyURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("clips_v1.json")
        if legacyURL.path != dataFileURL.path,
           let data = try? Data(contentsOf: legacyURL),
           let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) {
            saveItems(decoded)
            return decoded
        }
        return []
    }

    static func saveItems(_ items: [ClipItem]) {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: dataFileURL, options: [.atomic])
        }
    }

    static func loadImage(for item: ClipItem) -> UIImage? {
        guard let fileName = item.imageFileName else { return nil }
        let url = imagesDirURL.appendingPathComponent(fileName)
        if let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        let legacyURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ClipImages", isDirectory: true)
            .appendingPathComponent(fileName)
        return UIImage(contentsOfFile: legacyURL.path)
    }

    static func saveImageData(_ jpegData: Data, fileName: String) -> Bool {
        let url = imagesDirURL.appendingPathComponent(fileName)
        do {
            try jpegData.write(to: url, options: [.atomic])
            return true
        } catch {
            return false
        }
    }

    static func deleteImage(fileName: String) {
        try? FileManager.default.removeItem(at: imagesDirURL.appendingPathComponent(fileName))
    }

    @discardableResult
    static func captureFromPasteboard() -> ClipItem? {
        let pb = UIPasteboard.general
        var items = loadItems()

        if pb.hasImages, let image = pb.image, let jpegData = image.jpegData(compressionQuality: 0.85) {
            let digest = SHA256.hash(data: jpegData).map { String(format: "%02x", $0) }.joined()
            if let existingIdx = items.firstIndex(where: { $0.imageHash == digest }) {
                var existing = items.remove(at: existingIdx)
                existing.createdAt = Date()
                items.insert(existing, at: 0)
                saveItems(items)
                return existing
            }
            let id = UUID()
            let fileName = "\(id.uuidString).jpg"
            guard saveImageData(jpegData, fileName: fileName) else { return nil }
            let newItem = ClipItem(
                id: id,
                title: "Ảnh vừa sao chép",
                textContent: "Hình ảnh \(Int(image.size.width))×\(Int(image.size.height))",
                imageFileName: fileName,
                imageHash: digest,
                category: .image,
                isPinned: false,
                createdAt: Date()
            )
            items.insert(newItem, at: 0)
            saveItems(items)
            return newItem
        }

        let rawText: String?
        let overrideCategory: ClipCategory?
        if pb.hasURLs, let url = pb.url {
            rawText = url.absoluteString
            overrideCategory = .link
        } else if pb.hasStrings, let str = pb.string {
            rawText = str
            overrideCategory = nil
        } else {
            return nil
        }

        guard let cleaned = rawText?.trimmingCharacters(in: .whitespacesAndNewlines), !cleaned.isEmpty else {
            return nil
        }

        if let existingIdx = items.firstIndex(where: { !$0.isImage && $0.textContent == cleaned }) {
            var existing = items.remove(at: existingIdx)
            existing.createdAt = Date()
            items.insert(existing, at: 0)
            saveItems(items)
            return existing
        }

        let category = overrideCategory ?? ClipCategorizer.categorize(text: cleaned)
        let newItem = ClipItem(
            title: ClipCategorizer.defaultTitle(for: cleaned, category: category),
            textContent: cleaned,
            imageFileName: nil,
            imageHash: nil,
            category: category,
            isPinned: false,
            createdAt: Date()
        )
        items.insert(newItem, at: 0)
        saveItems(items)
        return newItem
    }
}
