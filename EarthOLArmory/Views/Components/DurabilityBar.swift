import SwiftUI
import ArmoryCore

/// 耐久度血条组件
struct DurabilityBar: View {
    let percentage: Double
    var height: CGFloat = 6
    var showLabel: Bool = true

    var grade: DurabilityGrade {
        DurabilityGrade.from(percentage: percentage)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if showLabel {
                HStack(spacing: 4) {
                    Text("耐久")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(RPGTheme.textMuted)
                    Spacer()
                    Text("\(Int(percentage.rounded()))% · \(grade.displayName)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(grade.color)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [grade.color.opacity(0.85), grade.color],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(2, geo.size.width * CGFloat(min(1, max(0, percentage / 100)))))
                }
            }
            .frame(height: height)
        }
    }
}
