import UIKit
import ArmoryCore

/// 本地装备图片存储（用户照片存 Application Support，内置百科图从 App Bundle 零网络毫秒加载并内存缓存）
enum ImageStorage {
    private static let bundledCache = NSCache<NSString, UIImage>()

    static var imagesDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("EarthOLArmory/Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 从 App 内置资源目录 `CatalogImages/` 零延迟离线加载百科/配色图片
    static func loadBundled(named name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        let key = name as NSString
        if let cached = bundledCache.object(forKey: key) {
            return cached
        }
        let url = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "CatalogImages")
            ?? Bundle.main.url(forResource: name, withExtension: "jpg")
        guard let url, let image = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        bundledCache.setObject(image, forKey: key)
        return image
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

    /// 导出某件装备的压缩 JPEG Data（用于 AI 真实试穿参考图）
    static func jpegData(for item: GearItem) -> Data? {
        let img = load(fileName: item.imageFileName)
            ?? loadBundled(named: item.bundledImageName ?? item.primaryColor.bundledImageName)
        return img?.jpegData(compressionQuality: 0.72)
    }

    static func saveTryOn(_ data: Data, key: String) -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        let dir = imagesDirectory.appendingPathComponent("TryOnCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(key)
        if let jpg = image.jpegData(compressionQuality: 0.85) {
            try? jpg.write(to: url, options: [.atomic])
        }
        return image
    }

    static func loadTryOn(key: String) -> UIImage? {
        let url = imagesDirectory.appendingPathComponent("TryOnCache", isDirectory: true).appendingPathComponent(key)
        return UIImage(contentsOfFile: url.path)
    }

    static func delete(fileName: String?) {
        guard let fileName, !fileName.isEmpty else { return }
        let url = imagesDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: url)
    }

    /// 下载远程商品图（带移动端浏览器 UA 与防盗链兜底缩略图重试）
    static func downloadImage(from urlString: String, fallbackURL: String? = nil) async -> UIImage? {
        let urls = [urlString, fallbackURL]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        for raw in urls {
            guard let url = URL(string: raw) else { continue }
            var req = URLRequest(url: url, timeoutInterval: 12)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            req.setValue("image/webp,image/apng,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let image = UIImage(data: data),
                      image.size.width >= 60, image.size.height >= 60 else { continue }
                return image
            } catch {
                continue
            }
        }
        return nil
    }

    static func downloadAndSave(
        from urlString: String,
        fallbackURL: String? = nil,
        preferredName: String? = nil
    ) async -> String? {
        guard let image = await downloadImage(from: urlString, fallbackURL: fallbackURL) else {
            return nil
        }
        return save(image, preferredName: preferredName)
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
