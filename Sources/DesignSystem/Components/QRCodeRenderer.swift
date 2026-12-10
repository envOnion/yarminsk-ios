import CoreImage
import UIKit

/// Shares the expensive Core Image context and bounds retained bitmap memory.
/// Access is serialized so simultaneous requests for one payload render only once.
final class QRCodeRenderer: @unchecked Sendable {
    static let shared = QRCodeRenderer()
    static let maximumPayloadBytes = 2_048

    private final class Entry {
        let image: UIImage?
        init(_ image: UIImage?) { self.image = image }
    }

    private let cache = NSCache<NSString, Entry>()
    private let lock = NSLock()
    private let generate: (String) -> UIImage?

    init(
        countLimit: Int = 32,
        totalCostLimit: Int = 16 * 1_024 * 1_024,
        generate: ((String) -> UIImage?)? = nil
    ) {
        cache.countLimit = countLimit
        cache.totalCostLimit = totalCostLimit
        let context = CIContext()
        self.generate = generate ?? { string in
            guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
            filter.setValue(Data(string.utf8), forKey: "inputMessage")
            filter.setValue("M", forKey: "inputCorrectionLevel")
            guard let output = filter.outputImage else { return nil }
            let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
            guard let image = context.createCGImage(scaled, from: scaled.extent) else { return nil }
            return UIImage(cgImage: image)
        }
    }

    // Only an explicit retry can bypass a cached failure. Successful bitmaps stay shared.
    func image(for payload: String, retryFailure: Bool = false) -> UIImage? {
        guard !payload.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              payload.utf8.count <= Self.maximumPayloadBytes else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let key = payload as NSString
        if let entry = cache.object(forKey: key), entry.image != nil || !retryFailure { return entry.image }
        let image = generate(payload)
        let cost = image?.cgImage.map { $0.bytesPerRow * $0.height } ?? 1
        cache.setObject(Entry(image), forKey: key, cost: cost)
        return image
    }
}
