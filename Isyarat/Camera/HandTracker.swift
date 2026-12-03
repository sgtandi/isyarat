import AVFoundation
import QuartzCore
import Vision

/// One detected hand. Joint positions are normalised to the (mirrored, portrait) camera image,
/// with the origin at the top-left so they line up with what the user sees on screen.
struct TrackedHand {
    let chirality: VNChirality
    let joints: [VNHumanHandPoseObservation.JointName: CGPoint]
}

struct TrackedFrame {
    let hands: [TrackedHand]
    /// Face bounding box in the same coordinates. Used to measure hand position relative to the body,
    /// so a sign made near the chin looks the same whether you sit close to the phone or far away.
    let face: CGRect?
    let time: TimeInterval
}

/// Runs the front camera and Apple's Vision hand-pose and face detectors on every frame.
/// Everything stays on the device: frames are analysed and dropped, never stored.
final class HandTracker: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    /// Portrait size of the analysed image (the 1280×720 preset, rotated). The overlay needs it
    /// to map normalised points onto an aspect-filled preview.
    static let imageSize = CGSize(width: 720, height: 1280)

    @Published private(set) var latest: TrackedFrame?
    @Published private(set) var permissionDenied = false
    @Published private(set) var cameraUnavailable = false

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "isyarat.hand-tracker")
    private let handRequest: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 2
        return r
    }()
    private let faceRequest = VNDetectFaceRectanglesRequest()
    private var configured = false

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted { self.run() } else { self.permissionDenied = true }
                }
            }
        default:
            permissionDenied = true
        }
    }

    func stop() {
        queue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func run() {
        queue.async { [self] in
            if !configured {
                guard configure() else {
                    DispatchQueue.main.async { self.cameraUnavailable = true }
                    return
                }
                configured = true
            }
            if !session.isRunning { session.startRunning() }
        }
    }

    private func configure() -> Bool {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1280x720

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return false }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)

        // Deliver upright, mirrored frames so Vision's coordinates match the selfie preview.
        if let connection = output.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
        }
        return true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([handRequest, faceRequest])
        } catch {
            return
        }

        var hands: [TrackedHand] = []
        for observation in handRequest.results ?? [] {
            guard let points = try? observation.recognizedPoints(.all) else { continue }
            var joints: [VNHumanHandPoseObservation.JointName: CGPoint] = [:]
            for (name, point) in points where point.confidence > 0.3 {
                // Vision's origin is bottom-left; flip to top-left.
                joints[name] = CGPoint(x: point.location.x, y: 1 - point.location.y)
            }
            if joints.count >= 12 {
                hands.append(TrackedHand(chirality: observation.chirality, joints: joints))
            }
        }

        let face = faceRequest.results?
            .max { $0.boundingBox.width < $1.boundingBox.width }
            .map { box -> CGRect in
                let r = box.boundingBox
                return CGRect(x: r.minX, y: 1 - r.maxY, width: r.width, height: r.height)
            }

        let frame = TrackedFrame(hands: hands, face: face, time: CACurrentMediaTime())
        DispatchQueue.main.async { self.latest = frame }
    }
}
