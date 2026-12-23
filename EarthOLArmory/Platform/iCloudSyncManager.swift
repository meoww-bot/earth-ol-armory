import Foundation
import ArmoryCore

/// iCloud Drive 文档容器双向同步引擎（Pro 会员专属，基于 NSFileCoordinator 安全合并）
@MainActor
final class iCloudSyncManager: ObservableObject {
    enum SyncState: Equatable {
        case idle
        case syncing
        case synced(Date)
        case unavailable(String)
        case failed(String)

        var label: String {
            switch self {
            case .idle: return "未同步"
            case .syncing: return "正在与 iCloud 同步..."
            case .synced(let date):
                let fmt = DateFormatter()
                fmt.dateFormat = "MM-dd HH:mm"
                return "已同步 · \(fmt.string(from: date))"
            case .unavailable(let reason): return reason
            case .failed(let err): return "同步失败：\(err)"
            }
        }
    }

    private static let enabledKey = "icloud.sync.enabled"
    private static let lastSyncKey = "icloud.sync.lastDate"

    @Published var isSyncEnabled: Bool {
        didSet { UserDefaults.standard.set(isSyncEnabled, forKey: Self.enabledKey) }
    }
    @Published private(set) var state: SyncState = .idle

    init() {
        self.isSyncEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        if let last = UserDefaults.standard.object(forKey: Self.lastSyncKey) as? Date {
            self.state = .synced(last)
        }
    }

    /// 检查当前 App 是否具备可用的 iCloud Drive 容器权限
    var isCloudContainerAvailable: Bool {
        FileManager.default.ubiquityIdentityToken != nil &&
        FileManager.default.url(forUbiquityContainerIdentifier: nil) != nil
    }

    private func cloudRootDirectory() -> URL? {
        guard let container = FileManager.default.url(forUbiquityContainerIdentifier: nil) else {
            return nil
        }
        return container.appendingPathComponent("Documents/EarthOLArmory", isDirectory: true)
    }

    /// 执行一次双向合并同步（装备数据 JSON + 本地图片目录）
    func syncNow(localSnapshot: ArmorySnapshot, onMerged: (ArmorySnapshot) -> Void) async {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            state = .unavailable("请在系统「设置」登录 iCloud 并开启 iCloud 云盘。")
            return
        }
        guard let rootDir = cloudRootDirectory() else {
            state = .unavailable("当前未启用 iCloud 容器权限（需付费 Apple 开发者证书签名并勾选 iCloud Documents）。")
            return
        }

        state = .syncing

        let dataURL = rootDir.appendingPathComponent("armory-data.json")
        let cloudImagesDir = rootDir.appendingPathComponent("Images", isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: rootDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: cloudImagesDir, withIntermediateDirectories: true)

            // 1. 通过 NSFileCoordinator 安全读取云端快照
            let remoteSnapshot = try readCoordinatedSnapshot(at: dataURL)

            // 2. 智能合并本地与云端装备和套装（按 ID 去重，保留更新更丰富的条目）
            let merged = Self.merge(local: localSnapshot, remote: remoteSnapshot)

            // 3. 写回云端
            try writeCoordinatedSnapshot(merged, to: dataURL)

            // 4. 双向同步缺失的装备图片
            syncImages(localDir: ImageStorage.imagesDirectory, cloudDir: cloudImagesDir)

            // 5. 回写本地并更新状态
            onMerged(merged)
            let now = Date()
            UserDefaults.standard.set(now, forKey: Self.lastSyncKey)
            state = .synced(now)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    /// 合并本地和云端快照（优先保留穿着/养护记录更多或创建时间更新的版本）
    static func merge(local: ArmorySnapshot, remote: ArmorySnapshot?) -> ArmorySnapshot {
        guard let remote else { return local }

        var itemsByID: [UUID: GearItem] = [:]
        for item in remote.items {
            itemsByID[item.id] = item
        }
        for localItem in local.items {
            if let existing = itemsByID[localItem.id] {
                let localActivity = localItem.wearLogs.count + localItem.maintenanceLogs.count
                let remoteActivity = existing.wearLogs.count + existing.maintenanceLogs.count
                let localLatest = max(localItem.lastWornDate ?? localItem.createdAt, localItem.lastWashedDate ?? localItem.createdAt)
                let remoteLatest = max(existing.lastWornDate ?? existing.createdAt, existing.lastWashedDate ?? existing.createdAt)
                if localActivity > remoteActivity || (localActivity == remoteActivity && localLatest >= remoteLatest) {
                    itemsByID[localItem.id] = localItem
                }
            } else {
                itemsByID[localItem.id] = localItem
            }
        }

        var loadoutsByID: [UUID: SavedLoadout] = [:]
        for l in remote.savedLoadouts { loadoutsByID[l.id] = l }
        for l in local.savedLoadouts {
            if let existing = loadoutsByID[l.id] {
                if l.timesEquipped >= existing.timesEquipped {
                    loadoutsByID[l.id] = l
                }
            } else {
                loadoutsByID[l.id] = l
            }
        }

        let sortedItems = itemsByID.values.sorted { $0.createdAt > $1.createdAt }
        let sortedLoadouts = loadoutsByID.values.sorted { $0.createdAt > $1.createdAt }
        return ArmorySnapshot(
            items: sortedItems,
            savedLoadouts: sortedLoadouts,
            lastWeather: local.lastWeather ?? remote.lastWeather,
            customCityQuery: local.customCityQuery ?? remote.customCityQuery
        )
    }

    private func readCoordinatedSnapshot(at url: URL) throws -> ArmorySnapshot? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        var decoded: ArmorySnapshot?
        var readError: Error?

        coordinator.coordinate(readingItemAt: url, options: [], error: &coordError) { targetURL in
            do {
                let data = try Data(contentsOf: targetURL)
                let dec = JSONDecoder()
                dec.dateDecodingStrategy = .iso8601
                decoded = try dec.decode(ArmorySnapshot.self, from: data)
            } catch {
                readError = error
            }
        }
        if let err = coordError ?? readError { throw err }
        return decoded
    }

    private func writeCoordinatedSnapshot(_ snapshot: ArmorySnapshot, to url: URL) throws {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try enc.encode(snapshot)

        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        var writeError: Error?

        coordinator.coordinate(writingItemAt: url, options: .forReplacing, error: &coordError) { targetURL in
            do {
                try data.write(to: targetURL, options: [.atomic])
            } catch {
                writeError = error
            }
        }
        if let err = coordError ?? writeError { throw err }
    }

    private func syncImages(localDir: URL, cloudDir: URL) {
        let fm = FileManager.default
        let localFiles = (try? fm.contentsOfDirectory(atPath: localDir.path)) ?? []
        let cloudFiles = (try? fm.contentsOfDirectory(atPath: cloudDir.path)) ?? []
        let cloudSet = Set(cloudFiles)
        let localSet = Set(localFiles)

        for file in localFiles where file.hasSuffix(".jpg") && !cloudSet.contains(file) {
            try? fm.copyItem(at: localDir.appendingPathComponent(file), to: cloudDir.appendingPathComponent(file))
        }
        for file in cloudFiles where file.hasSuffix(".jpg") && !localSet.contains(file) {
            try? fm.copyItem(at: cloudDir.appendingPathComponent(file), to: localDir.appendingPathComponent(file))
        }
    }
}
