import SwiftUI
import PhotosUI
import UIKit
import ArmoryCore

/// 手动 / 拍照录入与编辑完整表单（支持相册、相机、主色自动提取、关键词一键估算属性）
struct ManualGearFormView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    var editingItem: GearItem?
    var draftItem: GearItem? = nil
    var embedInParentNav: Bool = false
    var onComplete: () -> Void

    @State private var name = ""
    @State private var brand = ""
    @State private var modelCode = ""
    @State private var slot: GearSlot = .shell
    @State private var rarity: GearRarity = .rare
    @State private var status: GearStatus = .ready
    @State private var material: MaterialCategory = .goreTex
    @State private var fabricDetail = ""
    @State private var primaryColor: GearColor = GearColor(name: "曜石黑", hex: "#1C1E22")
    @State private var officialColors: [GearColor] = []
    @State private var size = "M"
    @State private var weightText = ""
    @State private var storageLocation = "主衣柜"
    @State private var notes = ""
    @State private var sourceURL = ""

    // 六维属性
    @State private var warmth: Double = 40
    @State private var waterproof: Double = 20
    @State private var windproof: Double = 35
    @State private var breathability: Double = 70
    @State private var mobility: Double = 80
    @State private var versatility: Double = 80

    // 温区
    @State private var tempMinC: Double = 8
    @State private var tempMaxC: Double = 22

    // 耐久、购入地点与价格
    @State private var durability: Double = 100
    @State private var purchasePriceText = ""
    @State private var currency: CurrencyCode = .CNY
    @State private var purchaseDate = Date()
    @State private var purchaseLocation = ""

    // 词条/场景/风格
    @State private var selectedPerks: Set<GearPerk> = []
    @State private var selectedScenes: Set<OutfitScene> = [.commute]
    @State private var selectedStyles: Set<GearStyle> = [.minimalist]

    // 图片与拍照
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @State private var existingImageFileName: String?
    @State private var bundledImageName: String?
    @State private var remoteImageURL: String?
    @State private var showCamera = false
    @State private var showNoCameraAlert = false
    @State private var showImageURLAlert = false
    @State private var showAutoImagePicker = false
    @State private var imageURLInput = ""
    @State private var isDownloadingImage = false
    @State private var didLoadInitial = false

    var body: some View {
        Form {
            photoSection
            basicInfoSection
            colorSection
            statsSection
            tempSection
            economySection
            perksAndTagsSection
            notesSection
        }
        .scrollContentBackground(.hidden)
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .navigationTitle(editingItem != nil ? "编辑装备" : (embedInParentNav ? "录入新装备" : "确认入库"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !embedInParentNav {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(editingItem != nil ? "保存" : "入库") {
                    saveItem()
                }
                .bold()
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear {
            guard !didLoadInitial else { return }
            didLoadInitial = true
            if let source = editingItem ?? draftItem {
                loadFrom(source)
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run {
                        self.pickedImage = image
                        if let autoColor = ColorExtractor.extractDominantColor(from: image) {
                            self.primaryColor = autoColor
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                self.pickedImage = image
                if let autoColor = ColorExtractor.extractDominantColor(from: image) {
                    self.primaryColor = autoColor
                }
            }
        }
        .sheet(isPresented: $showAutoImagePicker) {
            AutoImagePickerSheet(item: currentSearchProbeItem) { image, urlString in
                self.pickedImage = image
                self.remoteImageURL = urlString
                if self.editingItem == nil && self.officialColors.isEmpty,
                   let autoColor = ColorExtractor.extractDominantColor(from: image) {
                    self.primaryColor = autoColor
                }
            }
        }
        .alert("当前设备不支持相机", isPresented: $showNoCameraAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("模拟器无法调用物理摄像头，请点击「从相册选择」导入照片。")
        }
        .alert("粘贴装备图片链接", isPresented: $showImageURLAlert) {
            TextField("https://...", text: $imageURLInput)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
            Button("取消", role: .cancel) {}
            Button("下载图片") {
                Task { await downloadImageFromInput() }
            }
        } message: {
            Text("可直接粘贴官网或电商商品图链接，将自动下载并提取主色。")
        }
    }

    private var photoSection: some View {
        Section("装备照片（自动识别主色）") {
            HStack(spacing: 14) {
                Group {
                    if let pickedImage {
                        Image(uiImage: pickedImage).resizable().scaledToFill()
                    } else if let existing = ImageStorage.load(fileName: existingImageFileName) {
                        Image(uiImage: existing).resizable().scaledToFill()
                    } else if let bundled = ImageStorage.loadBundled(named: bundledImageName ?? primaryColor.bundledImageName) {
                        Image(uiImage: bundled).resizable().scaledToFill()
                    } else if let remote = remoteImageURL, let url = URL(string: remote) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img): img.resizable().scaledToFill()
                            default: photoPlaceholder
                            }
                        }
                    } else {
                        photoPlaceholder
                    }
                }
                .frame(width: 82, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(rarity.color.opacity(0.6), lineWidth: 1.4)
                )

                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        if CameraPicker.isCameraAvailable {
                            showCamera = true
                        } else {
                            showNoCameraAlert = true
                        }
                    } label: {
                        Label("拍照录入", systemImage: "camera.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentGold)
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("从相册选择", systemImage: "photo.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentCyan)
                    }

                    HStack(spacing: 12) {
                        Button {
                            showAutoImagePicker = true
                        } label: {
                            Label("自动获取图片", systemImage: "sparkles")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(RPGTheme.accentGold)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && brand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        Button {
                            imageURLInput = remoteImageURL ?? ""
                            showImageURLAlert = true
                        } label: {
                            Label(isDownloadingImage ? "下载中..." : "粘贴链接", systemImage: "link")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(RPGTheme.accentEmerald)
                        }
                        .buttonStyle(.plain)
                        .disabled(isDownloadingImage)
                    }

                    Text("支持一键自动全网搜图、拍照、相册或链接导入")
                        .font(.system(size: 10))
                        .foregroundStyle(RPGTheme.textMuted)
                }
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var photoPlaceholder: some View {
        ZStack {
            primaryColor.swiftUIColor.opacity(0.45)
            Image(systemName: slot.sfSymbol)
                .font(.system(size: 28))
                .foregroundStyle(.white.opacity(0.85))
        }
    }

    private var basicInfoSection: some View {
        Section {
            TextField("装备名称（如 Beta LT Jacket）", text: $name)
                .listRowBackground(RPGTheme.bgCard)
            TextField("品牌（如 Arc'teryx 始祖鸟）", text: $brand)
                .listRowBackground(RPGTheme.bgCard)
            TextField("型号/货号（可选）", text: $modelCode)
                .listRowBackground(RPGTheme.bgCard)

            Button {
                applySmartInference()
            } label: {
                Label("根据名称与品牌一键智能估算属性", systemImage: "wand.and.stars")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.accentGold)
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            .listRowBackground(RPGTheme.bgCard)

            Picker("槽位", selection: $slot) {
                ForEach(GearSlot.allCases) { s in
                    Text(s.displayName).tag(s)
                }
            }
            .listRowBackground(RPGTheme.bgCard)

            Picker("稀有度", selection: $rarity) {
                ForEach(GearRarity.allCases) { r in
                    Text(r.displayName).tag(r)
                }
            }
            .listRowBackground(RPGTheme.bgCard)

            Picker("材质类别", selection: $material) {
                ForEach(MaterialCategory.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .listRowBackground(RPGTheme.bgCard)

            TextField("面料详情（如 N40d 3L GORE-TEX）", text: $fabricDetail)
                .listRowBackground(RPGTheme.bgCard)

            Picker("当前状态", selection: $status) {
                ForEach(GearStatus.allCases) { st in
                    Text(st.displayName).tag(st)
                }
            }
            .listRowBackground(RPGTheme.bgCard)
        } header: {
            Text("基础档案")
        }
    }

    private var colorSection: some View {
        Section("装备配色（与官方配色一致）") {
            HStack {
                ColorSwatchBadge(color: primaryColor)
                Spacer()
                Text(primaryColor.family.displayName)
                    .font(.caption)
                    .foregroundStyle(RPGTheme.textMuted)
            }
            .listRowBackground(RPGTheme.bgCard)

            if !officialColors.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("官方配色（点击切换）")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(RPGTheme.accentGold)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(officialColors) { color in
                                colorCircleButton(color, width: 58)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(RPGTheme.bgCard)
            }

            VStack(alignment: .leading, spacing: 6) {
                if !officialColors.isEmpty {
                    Text("更多通用色板")
                        .font(.system(size: 10))
                        .foregroundStyle(RPGTheme.textMuted)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(GearColor.presets) { preset in
                            colorCircleButton(preset, width: 44)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private func colorCircleButton(_ color: GearColor, width: CGFloat) -> some View {
        Button {
            primaryColor = color
            if let bName = color.bundledImageName, !bName.isEmpty {
                bundledImageName = bName
                pickedImage = nil
                existingImageFileName = nil
            }
            if let colorwayImg = color.imageURL, !colorwayImg.isEmpty {
                remoteImageURL = colorwayImg
                if color.bundledImageName == nil {
                    bundledImageName = nil
                    pickedImage = nil
                    existingImageFileName = nil
                }
            }
        } label: {
            VStack(spacing: 3) {
                Circle()
                    .fill(color.swiftUIColor)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Circle().strokeBorder(
                            primaryColor.hex.caseInsensitiveCompare(color.hex) == .orderedSame && primaryColor.name == color.name ? RPGTheme.accentGold : .white.opacity(0.25),
                            lineWidth: primaryColor.hex.caseInsensitiveCompare(color.hex) == .orderedSame && primaryColor.name == color.name ? 2.5 : 1
                        )
                    )
                Text(color.name)
                    .font(.system(size: 9))
                    .foregroundStyle(RPGTheme.textSecondary)
                    .lineLimit(1)
                if let tag = color.seasonTag {
                    Text(tag)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(color.isHistoric ? RPGTheme.textMuted : RPGTheme.accentEmerald)
                        .lineLimit(1)
                }
            }
            .frame(width: width)
        }
        .buttonStyle(.plain)
    }

    private var statsSection: some View {
        Section("六维核心属性 (0~100)") {
            statSlider("保暖", value: $warmth, color: Color(hex: "#F97316"))
            statSlider("防水", value: $waterproof, color: Color(hex: "#38BDF8"))
            statSlider("防风", value: $windproof, color: Color(hex: "#22D3EE"))
            statSlider("透气", value: $breathability, color: Color(hex: "#34D399"))
            statSlider("机动", value: $mobility, color: Color(hex: "#A78BFA"))
            statSlider("百搭", value: $versatility, color: Color(hex: "#FBBF24"))
        }
    }

    private func statSlider(_ label: String, value: Binding<Double>, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 38, alignment: .leading)
            Slider(value: value, in: 0...100, step: 1)
                .tint(color)
            Text("\(Int(value.wrappedValue))")
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundStyle(RPGTheme.textPrimary)
                .frame(width: 30, alignment: .trailing)
        }
        .listRowBackground(RPGTheme.bgCard)
    }

    private var tempSection: some View {
        Section("适用温度范围 (°C)") {
            Stepper(value: $tempMinC, in: -35...40, step: 1) {
                Text("舒适下限：\(Int(tempMinC))°C")
                    .monospacedDigit()
            }
            .listRowBackground(RPGTheme.bgCard)

            Stepper(value: $tempMaxC, in: -25...45, step: 1) {
                Text("舒适上限：\(Int(tempMaxC))°C")
                    .monospacedDigit()
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var economySection: some View {
        Section("耐久度、购入时间、地点与价格") {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("当前耐久度")
                    Spacer()
                    Text("\(Int(durability))%")
                        .fontWeight(.bold)
                        .foregroundStyle(DurabilityGrade.from(percentage: durability).color)
                }
                Slider(value: $durability, in: 0...100, step: 1)
                    .tint(DurabilityGrade.from(percentage: durability).color)
            }
            .listRowBackground(RPGTheme.bgCard)

            HStack {
                Picker("币种", selection: $currency) {
                    ForEach(CurrencyCode.allCases) { code in
                        Text(code.rawValue).tag(code)
                    }
                }
                .labelsHidden()
                .frame(width: 82)
                TextField("实付价格", text: $purchasePriceText)
                    .keyboardType(.decimalPad)
            }
            .listRowBackground(RPGTheme.bgCard)

            DatePicker("购入时间", selection: $purchaseDate, displayedComponents: .date)
                .listRowBackground(RPGTheme.bgCard)

            HStack {
                Text("已持续持有")
                Spacer()
                Text(GearItem(name: "", slot: slot, purchaseDate: purchaseDate).ownedDurationText)
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(RPGTheme.accentCyan)
            }
            .listRowBackground(RPGTheme.bgCard)

            TextField("购入地点（如 上海太古里专柜 / 官网 / 东京）", text: $purchaseLocation)
                .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var perksAndTagsSection: some View {
        Section("特殊词条与适用场景") {
            VStack(alignment: .leading, spacing: 8) {
                Text("适用场景").font(.caption).foregroundStyle(RPGTheme.textMuted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74))], spacing: 6) {
                    ForEach(OutfitScene.allCases) { scene in
                        togglePill(scene.displayName, isOn: selectedScenes.contains(scene), color: RPGTheme.accentGold) {
                            if selectedScenes.contains(scene) { selectedScenes.remove(scene) }
                            else { selectedScenes.insert(scene) }
                        }
                    }
                }
            }
            .listRowBackground(RPGTheme.bgCard)

            VStack(alignment: .leading, spacing: 8) {
                Text("风格标签").font(.caption).foregroundStyle(RPGTheme.textMuted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 68))], spacing: 6) {
                    ForEach(GearStyle.allCases) { style in
                        togglePill(style.displayName, isOn: selectedStyles.contains(style), color: RPGTheme.accentViolet) {
                            if selectedStyles.contains(style) { selectedStyles.remove(style) }
                            else { selectedStyles.insert(style) }
                        }
                    }
                }
            }
            .listRowBackground(RPGTheme.bgCard)

            VStack(alignment: .leading, spacing: 8) {
                Text("RPG 特殊词条").font(.caption).foregroundStyle(RPGTheme.textMuted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 6) {
                    ForEach(GearPerk.allCases) { perk in
                        togglePill(perk.displayName, isOn: selectedPerks.contains(perk), color: RPGTheme.accentEmerald) {
                            if selectedPerks.contains(perk) { selectedPerks.remove(perk) }
                            else { selectedPerks.insert(perk) }
                        }
                    }
                }
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var notesSection: some View {
        Section("补充信息") {
            TextField("尺码（如 M / 42）", text: $size)
                .listRowBackground(RPGTheme.bgCard)
            TextField("重量（克，可选）", text: $weightText)
                .keyboardType(.numberPad)
                .listRowBackground(RPGTheme.bgCard)
            TextField("存放位置（如 玄关挂衣区）", text: $storageLocation)
                .listRowBackground(RPGTheme.bgCard)
            TextField("官网来源链接（可选）", text: $sourceURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .listRowBackground(RPGTheme.bgCard)
            TextField("备注", text: $notes, axis: .vertical)
                .lineLimit(2...4)
                .listRowBackground(RPGTheme.bgCard)
        }
    }

    private func togglePill(_ text: String, isOn: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 11, weight: isOn ? .bold : .medium))
                .foregroundStyle(isOn ? .black : RPGTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .background(isOn ? color : RPGTheme.bgElevated)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func applySmartInference() {
        let priceVal = Double(purchasePriceText).map { $0 * currency.approxRateToCNY }
        let res = AttributeInferrer.infer(from: "\(brand) \(name) \(fabricDetail) \(notes)", priceCNY: priceVal)
        slot = res.slot
        rarity = res.rarity
        material = res.material
        warmth = Double(res.stats.warmth)
        waterproof = Double(res.stats.waterproof)
        windproof = Double(res.stats.windproof)
        breathability = Double(res.stats.breathability)
        mobility = Double(res.stats.mobility)
        versatility = Double(res.stats.versatility)
        tempMinC = res.tempRange.minC
        tempMaxC = res.tempRange.maxC
        selectedPerks = Set(res.perks)
        selectedScenes = Set(res.scenes)
        selectedStyles = Set(res.styles)
        if let col = res.inferredColor {
            primaryColor = col
        }
        viewModel.showToast("已智能推断 \(slot.displayName) 属性与温区")
    }

    private func loadFrom(_ item: GearItem) {
        name = item.name
        brand = item.brand
        modelCode = item.modelCode
        slot = item.slot
        rarity = item.rarity
        status = item.status
        material = item.material
        fabricDetail = item.fabricDetail
        primaryColor = item.primaryColor
        officialColors = item.officialColors ?? []
        size = item.size
        weightText = item.weightGrams.map { "\($0)" } ?? ""
        storageLocation = item.storageLocation
        notes = item.notes
        sourceURL = item.sourceURL ?? ""
        warmth = Double(item.stats.warmth)
        waterproof = Double(item.stats.waterproof)
        windproof = Double(item.stats.windproof)
        breathability = Double(item.stats.breathability)
        mobility = Double(item.stats.mobility)
        versatility = Double(item.stats.versatility)
        tempMinC = item.tempRange.minC
        tempMaxC = item.tempRange.maxC
        durability = item.durability
        purchasePriceText = item.purchasePrice > 0 ? String(format: "%.0f", item.purchasePrice) : ""
        currency = item.currency
        purchaseDate = item.purchaseDate
        purchaseLocation = item.purchaseChannel
        selectedPerks = Set(item.perks)
        selectedScenes = Set(item.scenes)
        selectedStyles = Set(item.styles)
        existingImageFileName = item.imageFileName
        bundledImageName = item.bundledImageName ?? item.primaryColor.bundledImageName
        remoteImageURL = item.remoteImageURL
    }

    private func saveItem() {
        let savedFileName: String?
        if let pickedImage {
            savedFileName = ImageStorage.save(pickedImage, preferredName: existingImageFileName)
        } else {
            savedFileName = existingImageFileName
        }

        let item = GearItem(
            id: editingItem?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespaces),
            brand: brand.trimmingCharacters(in: .whitespaces),
            modelCode: modelCode.trimmingCharacters(in: .whitespaces),
            slot: slot,
            rarity: rarity,
            status: status,
            primaryColor: primaryColor,
            officialColors: officialColors.isEmpty ? nil : officialColors,
            imageFileName: savedFileName,
            bundledImageName: pickedImage != nil ? nil : bundledImageName,
            remoteImageURL: remoteImageURL,
            stats: GearStats(
                warmth: Int(warmth),
                waterproof: Int(waterproof),
                windproof: Int(windproof),
                breathability: Int(breathability),
                mobility: Int(mobility),
                versatility: Int(versatility)
            ),
            tempRange: TempRange(minC: min(tempMinC, tempMaxC), maxC: max(tempMinC, tempMaxC)),
            material: material,
            fabricDetail: fabricDetail,
            weightGrams: Int(weightText),
            size: size,
            perks: Array(selectedPerks),
            styles: selectedStyles.isEmpty ? [.minimalist] : Array(selectedStyles),
            scenes: selectedScenes.isEmpty ? [.commute] : Array(selectedScenes),
            seasons: editingItem?.seasons ?? [.spring, .autumn],
            durability: durability,
            maxDurability: editingItem?.maxDurability ?? 100,
            wearCount: editingItem?.wearCount ?? 0,
            wearsSinceWash: editingItem?.wearsSinceWash ?? 0,
            lastWornDate: editingItem?.lastWornDate,
            lastWashedDate: editingItem?.lastWashedDate,
            purchaseDate: purchaseDate,
            purchasePrice: Double(purchasePriceText) ?? 0,
            retailPrice: editingItem?.retailPrice ?? draftItem?.retailPrice,
            currency: currency,
            purchaseChannel: purchaseLocation.trimmingCharacters(in: .whitespacesAndNewlines),
            targetCostPerWear: editingItem?.targetCostPerWear ?? 20,
            sourceURL: sourceURL.isEmpty ? nil : sourceURL,
            storageLocation: storageLocation,
            notes: notes,
            wearLogs: editingItem?.wearLogs ?? [],
            maintenanceLogs: editingItem?.maintenanceLogs ?? []
        )

        if editingItem != nil {
            viewModel.updateGear(item)
            viewModel.showToast("已更新：\(item.name)")
        } else {
            viewModel.addGear(item)
        }
        onComplete()
    }

    private var currentSearchProbeItem: GearItem {
        GearItem(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            brand: brand.trimmingCharacters(in: .whitespacesAndNewlines),
            modelCode: modelCode.trimmingCharacters(in: .whitespacesAndNewlines),
            slot: slot,
            primaryColor: primaryColor,
            sourceURL: sourceURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : sourceURL
        )
    }

    private func downloadImageFromInput() async {
        let trimmed = imageURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isDownloadingImage = true
        defer { isDownloadingImage = false }
        if let image = await ImageStorage.downloadImage(from: trimmed) {
            await MainActor.run {
                self.pickedImage = image
                self.remoteImageURL = trimmed
                if self.editingItem == nil && self.officialColors.isEmpty,
                   let autoColor = ColorExtractor.extractDominantColor(from: image) {
                    self.primaryColor = autoColor
                }
            }
        }
    }
}
