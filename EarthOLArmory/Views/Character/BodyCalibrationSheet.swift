import SwiftUI
import ArmoryCore

/// 角色体型实时校准面板（实时驱动高清 3D 拟人角色的性别、身高、体重与身形轮廓）
struct BodyCalibrationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    @State private var draft: CharacterProfile

    init(viewModel: AppViewModel) {
        self.viewModel = viewModel
        _draft = State(initialValue: viewModel.characterProfile)
    }

    private var heightBinding: Binding<Double> {
        Binding(
            get: { Double(draft.heightCm) },
            set: { draft.heightCm = Int($0.rounded()) }
        )
    }

    private var weightBinding: Binding<Double> {
        Binding(
            get: { Double(draft.weightKg) },
            set: { draft.weightKg = Int($0.rounded()) }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                RPGTheme.bgPrimary.ignoresSafeArea()

                RadialGradient(
                    colors: [
                        RPGTheme.accentCyan.opacity(0.16),
                        Color(hex: "#0F172A").opacity(0.45),
                        RPGTheme.bgPrimary
                    ],
                    center: UnitPoint(x: 0.5, y: 0.28),
                    startRadius: 12,
                    endRadius: 280
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    // 顶部实时 3D 拟人角色预览区
                    ZStack(alignment: .top) {
                        RealisticAvatarStageView(
                            profile: draft,
                            equippedBySlot: viewModel.equippedBySlot,
                            stageHeight: 312,
                            allowsDragTilt: true
                        )
                        .padding(.top, 14)

                        HStack(spacing: 8) {
                            Label(draft.compactSpecText, systemImage: "figure.stand")
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(RPGTheme.textPrimary)
                            Text("·")
                                .foregroundStyle(RPGTheme.textMuted)
                            Text(String(format: "BMI %.1f", draft.bmi))
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(RPGTheme.accentCyan)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color(hex: "#0F1522").opacity(0.86))
                        .overlay(Capsule().strokeBorder(RPGTheme.accentCyan.opacity(0.4), lineWidth: 1))
                        .clipShape(Capsule())
                        .padding(.top, 6)
                    }

                    // 底部毛玻璃校准参数面板
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            // 性别切换
                            VStack(alignment: .leading, spacing: 8) {
                                Text("角色性别")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(RPGTheme.textSecondary)
                                HStack(spacing: 10) {
                                    ForEach(CharacterGender.allCases) { gender in
                                        let selected = draft.gender == gender
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.18)) {
                                                draft.gender = gender
                                            }
                                        } label: {
                                            Text(gender.displayName)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(selected ? RPGTheme.accentCyan : RPGTheme.textSecondary)
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 9)
                                                .background(selected ? RPGTheme.accentCyan.opacity(0.14) : RPGTheme.bgElevated)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .strokeBorder(selected ? RPGTheme.accentCyan.opacity(0.85) : RPGTheme.borderSubtle, lineWidth: 1)
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            // 身高滑块
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text("身高")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(RPGTheme.textSecondary)
                                    Spacer()
                                    Text("\(draft.heightCm) cm")
                                        .font(.system(size: 15, weight: .heavy, design: .rounded).monospacedDigit())
                                        .foregroundStyle(RPGTheme.accentCyan)
                                }
                                Slider(value: heightBinding, in: 145...205, step: 1)
                                    .tint(RPGTheme.accentCyan)
                                HStack {
                                    Text("145 cm")
                                    Spacer()
                                    Text("175 cm")
                                    Spacer()
                                    Text("205 cm")
                                }
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(RPGTheme.textMuted)
                            }

                            // 体重滑块
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text("体重")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(RPGTheme.textSecondary)
                                    Spacer()
                                    Text("\(draft.weightKg) kg")
                                        .font(.system(size: 15, weight: .heavy, design: .rounded).monospacedDigit())
                                        .foregroundStyle(RPGTheme.accentGold)
                                }
                                Slider(value: weightBinding, in: 40...130, step: 1)
                                    .tint(RPGTheme.accentGold)
                                HStack {
                                    Text("40 kg")
                                    Spacer()
                                    Text("75 kg")
                                    Spacer()
                                    Text("130 kg")
                                }
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(RPGTheme.textMuted)
                            }

                            // 体型轮廓
                            VStack(alignment: .leading, spacing: 8) {
                                Text("身形轮廓")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(RPGTheme.textSecondary)
                                HStack(spacing: 8) {
                                    ForEach(BodyBuild.allCases) { build in
                                        let selected = draft.build == build
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.18)) {
                                                draft.build = build
                                            }
                                        } label: {
                                            Text(build.displayName)
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(selected ? RPGTheme.accentGold : RPGTheme.textSecondary)
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 9)
                                                .background(selected ? RPGTheme.accentGold.opacity(0.14) : RPGTheme.bgElevated)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .strokeBorder(selected ? RPGTheme.accentGold.opacity(0.85) : RPGTheme.borderSubtle, lineWidth: 1)
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            // 纤细幽灵描边应用按钮（与方案 B 统一）
                            Button {
                                viewModel.updateCharacterProfile(draft)
                                dismiss()
                            } label: {
                                Label("应用角色体型", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(RPGTheme.accentGold)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(RPGTheme.accentGold.opacity(0.16))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .strokeBorder(RPGTheme.accentGold.opacity(0.85), lineWidth: 1.2)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .shadow(color: RPGTheme.accentGold.opacity(0.24), radius: 8, y: 2)
                            }
                            .padding(.top, 2)
                        }
                        .padding(18)
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(RPGTheme.bgCard.opacity(0.96))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(RPGTheme.accentCyan.opacity(0.22), lineWidth: 1)
                            )
                            .ignoresSafeArea(edges: .bottom)
                    )
                }
            }
            .navigationTitle("角色体型校准")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("重置") {
                        draft = CharacterProfile()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(RPGTheme.textSecondary)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
