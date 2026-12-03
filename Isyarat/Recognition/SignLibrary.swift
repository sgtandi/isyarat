import Foundation

/// The user's recorded sign examples, saved on the device as JSON.
final class SignLibrary: ObservableObject {
    static let minimumSamples = 3
    static let recommendedSamples = 5

    @Published private(set) var samples: [SignSample] = [] {
        didSet { classifier = SignClassifier(samples: samples) }
    }
    private(set) var classifier = SignClassifier(samples: [])
    private let url: URL

    init(filename: String = "sign-samples.json") {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent(filename)
        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode([SignSample].self, from: data) {
            samples = saved
            classifier = SignClassifier(samples: saved)
        }
    }

    func count(for signID: String) -> Int {
        samples.lazy.filter { $0.signID == signID }.count
    }

    func isReady(for lesson: Lesson) -> Bool {
        lesson.signs.allSatisfy { count(for: $0.id) >= Self.minimumSamples }
    }

    func add(_ sample: SignSample) {
        samples.append(sample)
        save()
    }

    func removeAll(for signID: String) {
        samples.removeAll { $0.signID == signID }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(samples) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
