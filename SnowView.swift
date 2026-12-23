import SwiftUI

struct SnowView: View {
    let intensity: Double
    @Environment(\.scenePhase) private var phase
    @State private var origin = ProcessInfo.processInfo.systemUptime

    private struct Flake {
        let x = Double.random(in: 0..<1)
        let y = Double.random(in: 0..<1)
        let depth = Double.random(in: 0.15...1)
        let sway = Double.random(in: 5...24)
        let frequency = Double.random(in: 0.35...0.95)
        let angle = Double.random(in: 0...(2 * .pi))
    }

    private static let flakes = (0..<600).map { _ in Flake() }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0, paused: phase != .active)) { _ in
            let t = ProcessInfo.processInfo.systemUptime - origin
            Canvas { context, size in
                let w = Double(size.width) + 56
                let h = Double(size.height) + 10
                let count = Int(min(600, w * h / 1650) * min(1, max(0, intensity)))
                for flake in Self.flakes.prefix(count) {
                    let radius = 0.35 + 1.65 * flake.depth
                    let x = flake.x * w - 28 + flake.sway * sin(t * flake.frequency + flake.angle)
                    let y = (flake.y * h + t * (12 + 53 * flake.depth))
                        .truncatingRemainder(dividingBy: h) - 5
                    let rect = CGRect(x: x - radius, y: y - radius,
                                      width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect),
                                 with: .color(.white.opacity(0.16 + flake.depth * 0.68)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
