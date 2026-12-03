import Foundation

/// One recorded example of a sign: a short sequence of feature vectors.
struct SignSample: Codable, Identifiable {
    var id = UUID()
    let signID: String
    let frames: [[Float]]
    var recordedAt = Date()
}

struct SignPrediction {
    /// nil when nothing matched closely enough, or when the closest match was the neutral class.
    let signID: String?
    let distance: Float
    /// 0…1: how clearly the best sign beat the runner-up (1 − best / second-best distance).
    let confidence: Float
}

/// Nearest-neighbour classifier over movement sequences, using dynamic time warping (DTW) as the distance.
///
/// Why this and not a neural network: it learns from as few as 3 examples per sign, trains instantly on
/// the phone, and a new sign is just a new recording. DTW lets a sign match even if it is done faster
/// or slower than the example.
///
/// It also knows when to say "none of these": for every sign it measures how far apart that sign's own
/// examples are, and rejects live movement that is much further from all of them.
struct SignClassifier {
    private let examples: [String: [[[Float]]]]
    private let thresholds: [String: Float]

    init(samples: [SignSample]) {
        let grouped = Dictionary(grouping: samples, by: \.signID).mapValues { $0.map(\.frames) }
        examples = grouped
        thresholds = Dictionary(uniqueKeysWithValues: grouped.map { label, own in
            let others = grouped.filter { $0.key != label }.flatMap(\.value)
            return (label, Self.rejectionThreshold(own: own, others: others))
        })
    }

    var labels: Set<String> { Set(examples.keys) }

    func predict(_ sequence: [[Float]]) -> SignPrediction {
        let ranked = examples
            .map { label, seqs in (label, seqs.map { Self.dtw(sequence, $0) }.min() ?? .infinity) }
            .sorted { $0.1 < $1.1 }
        guard let best = ranked.first else {
            return SignPrediction(signID: nil, distance: .infinity, confidence: 0)
        }
        let runnerUp = ranked.dropFirst().first?.1 ?? .infinity
        let confidence: Float = runnerUp.isFinite && runnerUp > 0 ? max(0, 1 - best.1 / runnerUp) : 1
        let accepted = best.1 <= (thresholds[best.0] ?? .infinity) && best.0 != Sign.neutral.id
        return SignPrediction(signID: accepted ? best.0 : nil, distance: best.1, confidence: confidence)
    }

    /// How far live movement may be from a sign's examples and still count as that sign. The larger of:
    /// - spread: a margin beyond how far the examples are from each other (leave-one-out), and
    /// - halfway to the closest example of any *other* sign.
    /// The second rule matters because examples recorded back to back are very consistent, so spread
    /// alone would reject a perfectly good live attempt that is just slightly different.
    static func rejectionThreshold(own: [[[Float]]], others: [[[Float]]]) -> Float {
        guard own.count >= 2 else { return .infinity }
        let nearest = own.indices.map { i in
            own.indices.filter { $0 != i }.map { dtw(own[i], own[$0]) }.min() ?? .infinity
        }.sorted()
        let spread = max(nearest.last! * 1.5, nearest[nearest.count / 2] * 2.5)
        let halfwayToOthers = others.isEmpty ? 0 : 0.5 * own.flatMap { a in others.map { dtw(a, $0) } }.min()!
        return max(spread, halfwayToOthers)
    }

    /// Classic DTW with Euclidean frame distance, normalised by sequence length.
    static func dtw(_ a: [[Float]], _ b: [[Float]]) -> Float {
        let n = a.count, m = b.count
        guard n > 0, m > 0 else { return .infinity }
        var previous = [Float](repeating: .infinity, count: m + 1)
        var current = previous
        previous[0] = 0
        for i in 1...n {
            current[0] = .infinity
            for j in 1...m {
                let cost = euclidean(a[i - 1], b[j - 1])
                current[j] = cost + min(previous[j], current[j - 1], previous[j - 1])
            }
            swap(&previous, &current)
        }
        return previous[m] / Float(n + m)
    }

    static func euclidean(_ x: [Float], _ y: [Float]) -> Float {
        var sum: Float = 0
        for k in 0..<min(x.count, y.count) {
            let d = x[k] - y[k]
            sum += d * d
        }
        return sum.squareRoot()
    }
}
