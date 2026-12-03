import CoreGraphics
import Vision

/// Turns a camera frame into a fixed-length vector of numbers the classifier can compare.
///
/// For each of two hand slots and each of the 21 joints it records:
/// - where the joint is relative to the face, measured in face-widths (captures *where* a sign is made:
///   at the chest, beside the head, in front of the body), and
/// - where the joint is relative to the wrist, measured in palm-lengths (captures the *handshape*,
///   independent of where the hand is).
/// Plus one "hand present" flag per slot.
enum SignFeatures {
    static let joints: [VNHumanHandPoseObservation.JointName] = [
        .wrist,
        .thumbCMC, .thumbMP, .thumbIP, .thumbTip,
        .indexMCP, .indexPIP, .indexDIP, .indexTip,
        .middleMCP, .middlePIP, .middleDIP, .middleTip,
        .ringMCP, .ringPIP, .ringDIP, .ringTip,
        .littleMCP, .littlePIP, .littleDIP, .littleTip,
    ]
    static let valuesPerJoint = 4
    static let perHand = joints.count * valuesPerJoint + 1
    static let dimension = perHand * 2
    /// Every recording and every live window is resampled to this many frames before comparison.
    static let sequenceLength = 16
    private static let middleMCPIndex = 9

    static func vector(for frame: TrackedFrame) -> [Float] {
        let origin: CGPoint
        let scale: CGFloat
        if let face = frame.face {
            origin = CGPoint(x: face.midX, y: face.midY)
            scale = max(face.width, 0.05)
        } else {
            // No face in view: assume a typical selfie framing.
            origin = CGPoint(x: 0.5, y: 0.35)
            scale = 0.3
        }

        var v = [Float](repeating: 0, count: dimension)
        for (slot, hand) in slots(for: frame.hands).enumerated() {
            guard let hand else { continue }
            let base = slot * perHand
            let points = filledJoints(hand)
            let wrist = points[0]
            let palm = max(hypot(points[middleMCPIndex].x - wrist.x, points[middleMCPIndex].y - wrist.y), 0.01)
            for (i, p) in points.enumerated() {
                let o = base + i * valuesPerJoint
                v[o]     = clamp(Float((p.x - origin.x) / scale))
                v[o + 1] = clamp(Float((p.y - origin.y) / scale))
                v[o + 2] = clamp(Float((p.x - wrist.x) / palm))
                v[o + 3] = clamp(Float((p.y - wrist.y) / palm))
            }
            v[base + perHand - 1] = 2 // presence flag, weighted so a missing hand counts as a real difference
        }
        return v
    }

    /// Puts each hand in a stable slot (0 = left, 1 = right) so a two-handed sign compares like with like.
    static func slots(for hands: [TrackedHand]) -> [TrackedHand?] {
        var slots: [TrackedHand?] = [nil, nil]
        for hand in hands.prefix(2) {
            var i: Int
            switch hand.chirality {
            case .left: i = 0
            case .right: i = 1
            default: i = (hand.joints[.wrist]?.x ?? 0.5) < 0.5 ? 0 : 1
            }
            if slots[i] != nil { i = 1 - i }
            if slots[i] == nil { slots[i] = hand }
        }
        return slots
    }

    /// Fills joints Vision wasn't confident about with the wrist (or the hand's centre).
    static func filledJoints(_ hand: TrackedHand) -> [CGPoint] {
        let known = joints.compactMap { hand.joints[$0] }
        let n = CGFloat(max(known.count, 1))
        let centre = CGPoint(x: known.reduce(0) { $0 + $1.x } / n, y: known.reduce(0) { $0 + $1.y } / n)
        let fallback = hand.joints[.wrist] ?? centre
        return joints.map { hand.joints[$0] ?? fallback }
    }

    /// Linear resampling to a fixed number of frames, so a slow and a quick version of a sign line up.
    static func resample(_ frames: [[Float]], to count: Int = sequenceLength) -> [[Float]] {
        guard let first = frames.first else { return [] }
        guard frames.count > 1, count > 1 else { return Array(repeating: first, count: count) }
        return (0..<count).map { i in
            let t = Float(i) * Float(frames.count - 1) / Float(count - 1)
            let lo = Int(t)
            let hi = min(lo + 1, frames.count - 1)
            let w = t - Float(lo)
            return zip(frames[lo], frames[hi]).map { $0 * (1 - w) + $1 * w }
        }
    }

    private static func clamp(_ x: Float) -> Float { max(-6, min(6, x)) }
}
