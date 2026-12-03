import SwiftUI
import Vision

/// Draws the detected hand skeletons over the camera preview, so the user can see what the app sees.
struct HandOverlay: View {
    let frame: TrackedFrame?

    private static let chains: [[VNHumanHandPoseObservation.JointName]] = [
        [.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip],
        [.wrist, .indexMCP, .indexPIP, .indexDIP, .indexTip],
        [.wrist, .middleMCP, .middlePIP, .middleDIP, .middleTip],
        [.wrist, .ringMCP, .ringPIP, .ringDIP, .ringTip],
        [.wrist, .littleMCP, .littlePIP, .littleDIP, .littleTip],
        [.indexMCP, .middleMCP, .ringMCP, .littleMCP],
    ]

    var body: some View {
        Canvas { context, size in
            guard let frame else { return }
            let map = AspectFillMapping(image: HandTracker.imageSize, view: size)
            for hand in frame.hands {
                for chain in Self.chains {
                    var path = Path()
                    var started = false
                    for joint in chain {
                        guard let p = hand.joints[joint] else { started = false; continue }
                        let point = map.point(p)
                        if started { path.addLine(to: point) } else { path.move(to: point); started = true }
                    }
                    context.stroke(path, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
                for p in hand.joints.values {
                    let c = map.point(p)
                    context.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(Theme.accent))
                }
            }
        }
    }
}

/// Maps normalised image coordinates onto a view showing that image with aspect-fill.
struct AspectFillMapping {
    let scale: CGFloat
    let offset: CGPoint
    let imageSize: CGSize

    init(image: CGSize, view: CGSize) {
        scale = max(view.width / image.width, view.height / image.height)
        imageSize = image
        offset = CGPoint(x: (view.width - image.width * scale) / 2, y: (view.height - image.height * scale) / 2)
    }

    func point(_ normalised: CGPoint) -> CGPoint {
        CGPoint(x: offset.x + normalised.x * imageSize.width * scale,
                y: offset.y + normalised.y * imageSize.height * scale)
    }
}
