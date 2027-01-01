import SwiftUI

/// The island outline. With a notch, the top corners flare outwards so the black
/// runs into the screen edge; `flare == 0` gives a normal rounded pill.
/// `nonisolated`: SwiftUI may compute paths off the main thread.
nonisolated struct NotchShape: Shape {
    var flare: CGFloat
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    // Tells SwiftUI which numbers to interpolate during an animation.
    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(flare, .init(topRadius, bottomRadius)) }
        set { flare = newValue.first; topRadius = newValue.second.first; bottomRadius = newValue.second.second }
    }

    func path(in rect: CGRect) -> Path {
        guard flare > 0 else {
            return UnevenRoundedRectangle(
                topLeadingRadius: topRadius, bottomLeadingRadius: bottomRadius,
                bottomTrailingRadius: bottomRadius, topTrailingRadius: topRadius,
                style: .continuous).path(in: rect)
        }
        let l = rect.minX, r = rect.maxX, t = rect.minY, b = rect.maxY
        let f = flare, c = min(bottomRadius, rect.height - flare)
        var p = Path()
        p.move(to: CGPoint(x: l - f, y: t))
        p.addQuadCurve(to: CGPoint(x: l, y: t + f), control: CGPoint(x: l, y: t))
        p.addLine(to: CGPoint(x: l, y: b - c))
        p.addQuadCurve(to: CGPoint(x: l + c, y: b), control: CGPoint(x: l, y: b))
        p.addLine(to: CGPoint(x: r - c, y: b))
        p.addQuadCurve(to: CGPoint(x: r, y: b - c), control: CGPoint(x: r, y: b))
        p.addLine(to: CGPoint(x: r, y: t + f))
        p.addQuadCurve(to: CGPoint(x: r + f, y: t), control: CGPoint(x: r, y: t))
        p.closeSubpath()
        return p
    }
}
