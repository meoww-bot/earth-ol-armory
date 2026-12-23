import UIKit

/// 本地装备图片存储（压缩为 JPEG 保存在 Application Support/EarthOLArmory/Images）
enum ImageStorage {
    static var imagesDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("EarthOLArmory/Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func save(_ image: UIImage, preferredName: String? = nil) -> String? {
        let resized = resizeIfNeeded(image, maxDimension: 1200)
        guard let data = resized.jpegData(compressionQuality: 0.80) else { return nil }
        let fileName = preferredName ?? "\(UUID().uuidString).jpg"
        let url = imagesDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: [.atomic])
            return fileName
        } catch {
            return nil
        }
    }

    static func load(fileName: String?) -> UIImage? {
        guard let fileName, !fileName.isEmpty else { return nil }
        let url = imagesDirectory.appendingPathComponent(fileName)
        return UIImage(contentsOfFile: url.path)
    }

    static func delete(fileName: String?) {
        guard let fileName, !fileName.isEmpty else { return }
        let url = imagesDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: url)
    }

    static func downloadAndSave(from urlString: String) async -> String? {
        guard let url = URL(string: urlString) else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let image = UIImage(data: data) else { return nil }
            return save(image)
        } catch {
            return nil
        }
    }

    private static func resizeIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
