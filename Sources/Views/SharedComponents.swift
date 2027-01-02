import SwiftUI
import Charts
import UIKit

// MARK: - iOS 16+ Reusable Micro-Animation Helpers

struct BouncyButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

struct NumericContentTransitionModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.contentTransition(.numericText())
        } else {
            content
        }
    }
}

extension View {
    func numericContentTransition() -> some View {
        modifier(NumericContentTransitionModifier())
    }
}

enum WindowTransitionHelper {
    @MainActor
    static func crossDissolve(duration: TimeInterval = 0.34, updates: @escaping () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow }) ?? scenes.first?.windows.first
        guard let window = keyWindow else {
            updates()
            return
        }
        UIView.transition(
            with: window,
            duration: duration,
            options: [.transitionCrossDissolve, .allowUserInteraction],
            animations: {
                updates()
            }
        )
    }
}

// MARK: - iOS 16+ Compatible Empty State View

struct EmptyStateView: View {
    let title: String
    let systemImage: String
    let description: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(Color.secondary.opacity(0.65))
                .padding(.bottom, 2)

            Text(title)
                .font(.headline)
                .foregroundStyle(Color.primary)

            Text(description)
                .font(.subheadline)
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 36)
    }
}

// MARK: - iOS 16+ Compatible Donut Chart

struct DonutSlice: Identifiable {
    let id: String
    let amount: Double
    let color: Color
}

struct DonutChartView: View {
    let slices: [DonutSlice]
    let centerTitle: String
    let centerValue: String

    var body: some View {
        ZStack {
            if #available(iOS 17.0, *) {
                Chart(slices) { item in
                    SectorMark(
                        angle: .value("金额", item.amount),
                        innerRadius: .ratio(0.62),
                        angularInset: 2
                    )
                    .cornerRadius(5)
                    .foregroundStyle(item.color)
                }
            } else {
                FallbackDonutRings(slices: slices)
            }

            VStack(spacing: 3) {
                Text(centerTitle)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                Text(centerValue)
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            .frame(maxWidth: 112)
        }
        .frame(height: 210)
    }
}

private struct FallbackDonutRings: View {
    let slices: [DonutSlice]

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let lineWidth = size * 0.19
            let radius = (size - lineWidth) / 2
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let total = max(slices.reduce(0) { $0 + $1.amount }, 0.0001)
            let segments = computeSegments(total: total)

            ZStack {
                ForEach(segments) { seg in
                    Path { path in
                        path.addArc(
                            center: center,
                            radius: radius,
                            startAngle: .degrees(seg.startDeg),
                            endAngle: .degrees(seg.endDeg),
                            clockwise: false
                        )
                    }
                    .stroke(seg.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                }
            }
        }
    }

    private struct ArcSegment: Identifiable {
        let id: String
        let startDeg: Double
        let endDeg: Double
        let color: Color
    }

    private func computeSegments(total: Double) -> [ArcSegment] {
        var current = -90.0
        let gap = slices.count > 1 ? 2.2 : 0.0
        var result: [ArcSegment] = []
        for item in slices {
            let sweep = (item.amount / total) * 360.0
            let start = current + gap / 2
            let end = max(start + 0.5, current + sweep - gap / 2)
            result.append(ArcSegment(id: item.id, startDeg: start, endDeg: end, color: item.color))
            current += sweep
        }
        return result
    }
}
