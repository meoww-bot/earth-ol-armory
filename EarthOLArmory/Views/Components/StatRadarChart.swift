import SwiftUI
import ArmoryCore

/// 六维 RPG 装备属性雷达图（纯 SwiftUI Canvas 绘制）
struct StatRadarChart: View {
    let stats: GearStats
    var accentColor: Color = RPGTheme.accentGold
    var size: CGFloat = 210

    var body: some View {
        let dims = stats.dimensions
        let values = stats.normalizedValues

        ZStack {
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let radius = min(canvasSize.width, canvasSize.height) / 2 - 28
                let sides = 6

                // 绘制 4 层背景六边形网格
                for level in [0.25, 0.5, 0.75, 1.0] {
                    let levelCG = CGFloat(level)
                    var path = Path()
                    for i in 0..<sides {
                        let angle = angleFor(index: i, total: sides)
                        let pt = CGPoint(
                            x: center.x + CGFloat(cos(angle)) * radius * levelCG,
                            y: center.y + CGFloat(sin(angle)) * radius * levelCG
                        )
                        if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                    path.closeSubpath()
                    context.stroke(path, with: .color(.white.opacity(level == 1.0 ? 0.20 : 0.08)), lineWidth: 1)
                }

                // 绘制轴线
                for i in 0..<sides {
                    let angle = angleFor(index: i, total: sides)
                    var axis = Path()
                    axis.move(to: center)
                    axis.addLine(to: CGPoint(
                        x: center.x + CGFloat(cos(angle)) * radius,
                        y: center.y + CGFloat(sin(angle)) * radius
                    ))
                    context.stroke(axis, with: .color(.white.opacity(0.08)), lineWidth: 1)
                }

                // 绘制属性填充区
                var dataPath = Path()
                for i in 0..<sides {
                    let angle = angleFor(index: i, total: sides)
                    let val = CGFloat(max(0.08, values[i]))
                    let pt = CGPoint(
                        x: center.x + CGFloat(cos(angle)) * radius * val,
                        y: center.y + CGFloat(sin(angle)) * radius * val
                    )
                    if i == 0 { dataPath.move(to: pt) } else { dataPath.addLine(to: pt) }
                }
                dataPath.closeSubpath()
                context.fill(dataPath, with: .color(accentColor.opacity(0.26)))
                context.stroke(dataPath, with: .color(accentColor), lineWidth: 2)

                // 绘制顶点圆点
                for i in 0..<sides {
                    let angle = angleFor(index: i, total: sides)
                    let val = CGFloat(max(0.08, values[i]))
                    let pt = CGPoint(
                        x: center.x + CGFloat(cos(angle)) * radius * val,
                        y: center.y + CGFloat(sin(angle)) * radius * val
                    )
                    let dot = CGRect(x: pt.x - 3.5, y: pt.y - 3.5, width: 7, height: 7)
                    context.fill(Path(ellipseIn: dot), with: .color(Color(hex: dims[i].hexColor)))
                    context.stroke(Path(ellipseIn: dot), with: .color(RPGTheme.bgCard), lineWidth: 1)
                }
            }
            .frame(width: size, height: size)

            // 绘制六维文字标签
            ForEach(0..<dims.count, id: \.self) { i in
                let angle = angleFor(index: i, total: 6)
                let labelRadius = (size / 2) - 10
                let x = cos(angle) * Double(labelRadius)
                let y = sin(angle) * Double(labelRadius)

                VStack(spacing: 1) {
                    Text(dims[i].label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(RPGTheme.textSecondary)
                    Text("\(dims[i].value)")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color(hex: dims[i].hexColor))
                }
                .offset(x: x, y: y)
            }
        }
        .frame(width: size + 28, height: size + 22)
    }

    private func angleFor(index: Int, total: Int) -> Double {
        (Double(index) / Double(total)) * 2.0 * .pi - (.pi / 2.0)
    }
}
