import Vision
import XCTest
@testable import Isyarat

final class SignClassifierTests: XCTestCase {
    private func sequence(_ value: Float, wobble: Float = 0, length: Int = SignFeatures.sequenceLength) -> [[Float]] {
        (0..<length).map { i in
            [Float](repeating: value + wobble * sin(Float(i)), count: 8)
        }
    }

    func testDTWOfIdenticalSequencesIsZero() {
        let s = sequence(1, wobble: 0.3)
        XCTAssertEqual(SignClassifier.dtw(s, s), 0, accuracy: 1e-6)
    }

    func testDTWToleratesDifferentSpeeds() {
        // The same rise from 0 to 1, once over 8 frames and once over 16.
        let slow = (0..<16).map { [Float($0) / 15] }
        let fast = (0..<8).map { [Float($0) / 7] }
        let flat = (0..<16).map { _ in [Float(0.5)] }
        XCTAssertLessThan(SignClassifier.dtw(slow, fast), SignClassifier.dtw(slow, flat))
    }

    func testPicksNearestSign() {
        let samples = (0..<4).flatMap { i in [
            SignSample(signID: "halo", frames: sequence(0, wobble: 0.05 * Float(i))),
            SignSample(signID: "kamu", frames: sequence(3, wobble: 0.05 * Float(i))),
        ] }
        let classifier = SignClassifier(samples: samples)
        XCTAssertEqual(classifier.predict(sequence(0.1)).signID, "halo")
        XCTAssertEqual(classifier.predict(sequence(2.9)).signID, "kamu")
    }

    func testRejectsMovementFarFromEverySign() {
        let samples = (0..<4).map { i in SignSample(signID: "halo", frames: sequence(0, wobble: 0.05 * Float(i))) }
        let prediction = SignClassifier(samples: samples).predict(sequence(5))
        XCTAssertNil(prediction.signID)
    }

    func testNeutralIsNeverReportedAsASign() {
        let samples = (0..<3).map { _ in SignSample(signID: Sign.neutral.id, frames: sequence(0)) }
        XCTAssertNil(SignClassifier(samples: samples).predict(sequence(0)).signID)
    }

    func testResampleKeepsEndpoints() {
        let frames: [[Float]] = [[0], [1], [2], [3], [4]]
        let out = SignFeatures.resample(frames, to: 9)
        XCTAssertEqual(out.count, 9)
        XCTAssertEqual(out.first, [0])
        XCTAssertEqual(out.last, [4])
        XCTAssertEqual(out[4][0], 2, accuracy: 1e-6)
    }

    func testFeatureVectorShapeAndPresenceFlags() {
        var joints: [VNHumanHandPoseObservation.JointName: CGPoint] = [:]
        for (i, joint) in SignFeatures.joints.enumerated() {
            joints[joint] = CGPoint(x: 0.3 + CGFloat(i) * 0.005, y: 0.6)
        }
        let frame = TrackedFrame(hands: [TrackedHand(chirality: .right, joints: joints)],
                                 face: CGRect(x: 0.4, y: 0.2, width: 0.2, height: 0.25),
                                 time: 0)
        let v = SignFeatures.vector(for: frame)
        XCTAssertEqual(v.count, SignFeatures.dimension)
        XCTAssertEqual(v[SignFeatures.perHand - 1], 0, "left slot is empty")
        XCTAssertEqual(v[SignFeatures.dimension - 1], 2, "right slot is present")
    }
}
