import SwiftUI

struct MountainArtwork: View {
    var palette = 0

    private var sky: [Color] {
        switch palette % 4 {
        case 1: [.indigo.opacity(0.75), .orange.opacity(0.75)]
        case 2: [.cyan.opacity(0.65), .blue.opacity(0.72)]
        case 3: [.gray.opacity(0.8), .mint.opacity(0.5)]
        default: [.blue.opacity(0.72), .orange.opacity(0.58)]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                LinearGradient(colors: sky, startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(.white.opacity(0.75))
                    .frame(width: proxy.size.width * 0.16)
                    .blur(radius: 2)
                    .offset(x: proxy.size.width * 0.22, y: -proxy.size.height * 0.48)
                MountainLayer(peak: 0.30, depth: 0.78)
                    .fill(.black.opacity(0.45))
                MountainLayer(peak: 0.54, depth: 0.48)
                    .fill(.black.opacity(0.70))
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private struct MountainLayer: Shape {
    let peak: CGFloat
    let depth: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let valley = peak + (1 - peak) * 0.35
        let secondPeak = peak + (1 - peak) * 0.68
        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height * depth))
        path.addLine(to: CGPoint(x: rect.width * peak, y: rect.height * 0.28))
        path.addLine(to: CGPoint(x: rect.width * valley, y: rect.height * 0.68))
        path.addLine(to: CGPoint(x: rect.width * secondPeak, y: rect.height * 0.40))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height * 0.72))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}
