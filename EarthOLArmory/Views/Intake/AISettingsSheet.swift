import SwiftUI
import ArmoryCore

/// AI 搜索接口设置（支持 Gemini 原生 API 与 OpenAI 兼容格式，自动拉取可用模型及属性；API Key 仅存于本机 Keychain）
struct AISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onSaved: ((AIGearConfig) -> Void)?

    @State private var baseURL = "https://generativelanguage.googleapis.com/v1beta"
    @State private var model = "gemini-2.5-flash"
    @State private var apiKey = ""
    @State private var showKey = false
    @State private var showClearedNotice = false
    @State private var showSaveError = false

    // 自动获取模型列表
    @State private var fetchedModels: [AIModelInfo] = []
    @State private var isFetchingModels = false
    @State private var fetchError: String?

    private var selectedModelInfo: AIModelInfo? {
        let cleaned = model.hasPrefix("models/") ? String(model.dropFirst(7)) : model
        return fetchedModels.first { $0.id == cleaned || $0.rawName == model }
    }

    var body: some View {
        NavigationStack {
            Form {
                securityBannerSection
                presetsSection
                endpointSection
                modelsDiscoverySection

                if !apiKey.isEmpty {
                    Section {
                        Button(role: .destructive) {
                            let config = AIGearConfig(baseURL: baseURL, model: model, apiKey: "")
                            guard AISettingsStore.save(config) else {
                                showSaveError = true
                                return
                            }
                            apiKey = ""
                            fetchedModels = []
                            onSaved?(config)
                            showClearedNotice = true
                        } label: {
                            Label("从本机 Keychain 清除 API Key", systemImage: "trash")
                        }
                        .listRowBackground(RPGTheme.bgCard)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("AI 搜索设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let config = AIGearConfig(baseURL: baseURL, model: model, apiKey: apiKey)
                        guard AISettingsStore.save(config) else {
                            showSaveError = true
                            return
                        }
                        onSaved?(config)
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                let current = AISettingsStore.load()
                baseURL = current.baseURL
                model = current.model
                apiKey = current.apiKey
            }
            .alert("已清除 API Key", isPresented: $showClearedNotice) {
                Button("好", role: .cancel) {}
            }
            .alert("无法保存到 Keychain，请重试。", isPresented: $showSaveError) {
                Button("好", role: .cancel) {}
            }
        }
        .preferredColorScheme(.dark)
    }

    private var securityBannerSection: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(RPGTheme.accentEmerald)
                VStack(alignment: .leading, spacing: 3) {
                    Text("仅保存在本机 iOS Keychain")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("代码仓库与云端构建产物中不包含任何 API Key。请求由你的手机直接发往 Gemini 或所选服务商。")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var presetsSection: some View {
        Section("快捷预设") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AIGearConfig.presets, id: \.label) { preset in
                        let isSelected = baseURL == preset.baseURL && model == preset.model
                        Button {
                            baseURL = preset.baseURL
                            model = preset.model
                            fetchedModels = []
                            fetchError = nil
                        } label: {
                            Text(preset.label)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isSelected ? .black : RPGTheme.accentGold)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(isSelected ? RPGTheme.accentGold : RPGTheme.accentGold.opacity(0.14))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var endpointSection: some View {
        Section("接口配置（Gemini 原生 / OpenAI 兼容）") {
            VStack(alignment: .leading, spacing: 4) {
                Text("Base URL")
                    .font(.caption)
                    .foregroundStyle(RPGTheme.textMuted)
                TextField("https://generativelanguage.googleapis.com/v1beta", text: $baseURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .listRowBackground(RPGTheme.bgCard)

            VStack(alignment: .leading, spacing: 4) {
                Text("模型名称")
                    .font(.caption)
                    .foregroundStyle(RPGTheme.textMuted)
                TextField("gemini-2.5-flash", text: $model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .listRowBackground(RPGTheme.bgCard)

            VStack(alignment: .leading, spacing: 4) {
                Text("API Key")
                    .font(.caption)
                    .foregroundStyle(RPGTheme.textMuted)
                HStack {
                    if showKey {
                        TextField("AIza... 或 sk-...", text: $apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } else {
                        SecureField("AIza... 或 sk-...", text: $apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Button {
                        showKey.toggle()
                    } label: {
                        Image(systemName: showKey ? "eye.slash.fill" : "eye.fill")
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                }
                Text("Gemini API Key 可在 Google AI Studio (aistudio.google.com/apikey) 获取")
                    .font(.system(size: 10))
                    .foregroundStyle(RPGTheme.textMuted)
            }
            .listRowBackground(RPGTheme.bgCard)
        }
    }

    private var modelsDiscoverySection: some View {
        Section("自动拉取模型列表与属性") {
            Button {
                Task { await loadModels() }
            } label: {
                HStack {
                    if isFetchingModels {
                        ProgressView()
                            .tint(RPGTheme.accentGold)
                            .scaleEffect(0.85)
                        Text("正在从接口获取可用模型...")
                            .foregroundStyle(RPGTheme.accentGold)
                    } else {
                        Image(systemName: "arrow.down.circle.fill")
                            .foregroundStyle(RPGTheme.accentGold)
                        Text("自动获取可用模型及属性")
                            .fontWeight(.semibold)
                            .foregroundStyle(RPGTheme.accentGold)
                    }
                    Spacer()
                    if !fetchedModels.isEmpty {
                        Text("\(fetchedModels.count) 个")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                }
            }
            .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isFetchingModels)
            .listRowBackground(RPGTheme.bgCard)

            if let fetchError {
                Text(fetchError)
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.accentDanger)
                    .listRowBackground(RPGTheme.bgCard)
            }

            if let selected = selectedModelInfo {
                selectedModelDetailCard(selected)
                    .listRowBackground(RPGTheme.bgCard)
            }

            ForEach(fetchedModels) { item in
                let isCurrent = item.id == model || item.rawName == model
                Button {
                    model = item.id
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.displayName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(isCurrent ? RPGTheme.accentGold : RPGTheme.textPrimary)
                            Spacer()
                            if item.thinking == true {
                                Text("Thinking")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(RPGTheme.accentViolet)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(RPGTheme.accentViolet.opacity(0.16))
                                    .clipShape(Capsule())
                            }
                            if isCurrent {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(RPGTheme.accentGold)
                            }
                        }

                        Text(item.id)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(RPGTheme.textMuted)

                        HStack(spacing: 10) {
                            if item.inputTokenLimit != nil {
                                Text("输入 \(AIModelInfo.formatTokenCount(item.inputTokenLimit))")
                            }
                            if item.outputTokenLimit != nil {
                                Text("输出 \(AIModelInfo.formatTokenCount(item.outputTokenLimit))")
                            }
                            if let ver = item.version, !ver.isEmpty {
                                Text("v\(ver)")
                            }
                        }
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentCyan)
                    }
                    .padding(.vertical, 2)
                }
                .listRowBackground(isCurrent ? RPGTheme.accentGold.opacity(0.08) : RPGTheme.bgCard)
            }
        }
    }

    private func selectedModelDetailCard(_ info: AIModelInfo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("当前模型属性")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(RPGTheme.accentEmerald)
                Spacer()
                Text(info.rawName)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(RPGTheme.textMuted)
            }
            if let desc = info.description, !desc.isEmpty {
                Text(desc)
                    .font(.system(size: 11))
                    .foregroundStyle(RPGTheme.textSecondary)
            }
            HStack(spacing: 8) {
                attrBadge("输入", AIModelInfo.formatTokenCount(info.inputTokenLimit))
                attrBadge("输出", AIModelInfo.formatTokenCount(info.outputTokenLimit))
                if let temp = info.temperature {
                    attrBadge("Temp", String(format: "%.1f", temp))
                }
                if let topP = info.topP {
                    attrBadge("TopP", String(format: "%.2f", topP))
                }
            }
            if let topK = info.topK {
                Text("TopK: \(topK) · 最高温度: \(info.maxTemperature.map { String(format: "%.1f", $0) } ?? "—") · 思考模式: \(info.thinking == true ? "支持" : "无")")
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(RPGTheme.textMuted)
            }
        }
        .padding(.vertical, 4)
    }

    private func attrBadge(_ label: String, _ value: String) -> some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(RPGTheme.textMuted)
            Text(value)
                .font(.system(size: 11, weight: .bold).monospacedDigit())
                .foregroundStyle(RPGTheme.textPrimary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RPGTheme.bgElevated)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func loadModels() async {
        isFetchingModels = true
        fetchError = nil
        defer { isFetchingModels = false }
        let config = AIGearConfig(baseURL: baseURL, model: model, apiKey: apiKey)
        do {
            let list = try await AIGearSearchService.fetchModels(config: config)
            fetchedModels = list
            if list.isEmpty {
                fetchError = "接口返回了 0 个可用生成模型。"
            } else if !list.contains(where: { $0.id == model || $0.rawName == model }), let first = list.first {
                model = first.id
            }
        } catch {
            fetchError = error.localizedDescription
        }
    }
}
