import SwiftUI
import ArmoryCore

/// AI 搜索接口设置（API Key 仅保存在本机 iOS Keychain，绝不提交到代码仓库）
struct AISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onSaved: ((AIGearConfig) -> Void)?

    @State private var baseURL = "https://generativelanguage.googleapis.com/v1beta/openai"
    @State private var model = "gemini-2.5-flash"
    @State private var apiKey = ""
    @State private var showKey = false
    @State private var showClearedNotice = false
    @State private var showSaveError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(RPGTheme.accentEmerald)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("仅保存在本机 iOS Keychain")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(RPGTheme.textPrimary)
                            Text("代码仓库与云端构建产物中不包含任何 API Key。请求由你的手机直接发送给所选 AI 服务商。")
                                .font(.system(size: 11))
                                .foregroundStyle(RPGTheme.textSecondary)
                        }
                    }
                    .listRowBackground(RPGTheme.bgCard)
                }

                Section("快捷预设") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(AIGearConfig.presets, id: \.label) { preset in
                                Button {
                                    baseURL = preset.baseURL
                                    model = preset.model
                                } label: {
                                    let isSelected = baseURL == preset.baseURL && model == preset.model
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

                Section("接口配置（支持 Gemini / OpenAI 兼容格式）") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Base URL")
                            .font(.caption)
                            .foregroundStyle(RPGTheme.textMuted)
                        TextField("https://generativelanguage.googleapis.com/v1beta/openai", text: $baseURL)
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

                if !apiKey.isEmpty {
                    Section {
                        Button(role: .destructive) {
                            let config = AIGearConfig(baseURL: baseURL, model: model, apiKey: "")
                            guard AISettingsStore.save(config) else {
                                showSaveError = true
                                return
                            }
                            apiKey = ""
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
}
