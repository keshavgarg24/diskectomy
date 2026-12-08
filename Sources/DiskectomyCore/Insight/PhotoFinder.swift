import Foundation
import ImageIO
import Vision

public struct PhotoInfo: Identifiable, Hashable, Sendable {
    public var id: String { url.path }
    public let url: URL
    public let bytes: Int64
    public let width: Int
    public let height: Int
    public let taken: Date
    public var pixels: Int { width * height }
}

/// Photos that look like the same picture. The first one is the suggested keeper: the sharpest copy
/// (most pixels, then largest file, then the oldest). The rest are suggestions, never ticked for the user.
public struct SimilarGroup: Identifiable, Hashable, Sendable {
    public var id: String { photos[0].id }
    public let photos: [PhotoInfo]
    public var keeper: PhotoInfo { photos[0] }
    public var extras: [PhotoInfo] { Array(photos.dropFirst()) }
    public var reclaimable: Int64 { extras.reduce(0) { $0 + $1.bytes } }
}

/// Finds near-duplicate pictures with Apple's Vision image feature prints. Everything runs on this Mac.
/// It never looks inside Photos libraries: those are managed from the Photos app.
public struct PhotoFinder: Sendable {
    public static let defaultRoots = ["Pictures", "Desktop", "Downloads"]
    private static let extensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "webp", "bmp"]

    private let env: ScanEnvironment
    private let roots: [String]
    private let threshold: Float
    private let minimumBytes: Int64
    private let limit: Int
    /// How many neighbours (in time order) each picture is compared with. Similar shots are taken close together.
    private let window = 48

    public init(env: ScanEnvironment, roots: [String] = PhotoFinder.defaultRoots, threshold: Float = 0.32,
                minimumBytes: Int64 = 30_000, limit: Int = 4_000) {
        self.env = env; self.roots = roots; self.threshold = threshold; self.minimumBytes = minimumBytes; self.limit = limit
    }

    public func find(progress: ((String) -> Void)? = nil) -> [SimilarGroup] {
        progress?("Looking for pictures")
        let photos = collect()
        guard photos.count > 1 else { return [] }
        progress?("Comparing \(photos.count) pictures")
        let prints = featurePrints(photos)
        let order = photos.indices.sorted { photos[$0].taken < photos[$1].taken }
        var parent = Array(photos.indices)
        func root(_ i: Int) -> Int { var i = i; while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }; return i }
        for (n, i) in order.enumerated() {
            guard let a = prints[i] else { continue }
            for j in order[(n + 1)..<min(order.count, n + 1 + window)] {
                guard let b = prints[j] else { continue }
                var distance: Float = 0
                if (try? a.computeDistance(&distance, to: b)) != nil, distance < threshold {
                    parent[root(i)] = root(j)
                }
            }
        }
        let groups = Dictionary(grouping: photos.indices, by: root).values.filter { $0.count > 1 }
        return groups.map { members in
            let sorted = members.map { photos[$0] }.sorted {
                ($0.pixels, $0.bytes, $1.taken) > ($1.pixels, $1.bytes, $0.taken)
            }
            return SimilarGroup(photos: sorted)
        }.sorted { $0.reclaimable > $1.reclaimable }
    }

    private func collect() -> [PhotoInfo] {
        var urls: [URL] = []
        let fm = FileManager.default
        for root in roots {
            let base = URL(fileURLWithPath: env.home + "/" + root)
            guard let walker = fm.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .creationDateKey],
                                             options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in walker where Self.extensions.contains(url.pathExtension.lowercased()) {
                guard env.guardWall.allows(url), !env.isKept(url.path), !env.holdsKept(url.path) else { continue }
                urls.append(url)
            }
        }
        var infos: [PhotoInfo?] = Array(repeating: nil, count: urls.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: urls.count) { i in
            let info = Self.info(urls[i], minimumBytes: minimumBytes)
            lock.lock(); infos[i] = info; lock.unlock()
        }
        let all = infos.compactMap { $0 }.sorted { $0.taken > $1.taken }
        return Array(all.prefix(limit))
    }

    static func info(_ url: URL, minimumBytes: Int64) -> PhotoInfo? {
        var st = stat()
        guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFREG, Int64(st.st_size) >= minimumBytes,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        var taken = Date(timeIntervalSince1970: TimeInterval(st.st_birthtimespec.tv_sec))
        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any], let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let f = DateFormatter(); f.dateFormat = "yyyy:MM:dd HH:mm:ss"; f.locale = Locale(identifier: "en_US_POSIX")
            if let d = f.date(from: text) { taken = d }
        }
        return PhotoInfo(url: url, bytes: Int64(st.st_size), width: w, height: h, taken: taken)
    }

    private func featurePrints(_ photos: [PhotoInfo]) -> [VNFeaturePrintObservation?] {
        var out = [VNFeaturePrintObservation?](repeating: nil, count: photos.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: photos.count) { i in
            let print = autoreleasepool { Self.featurePrint(photos[i].url) }
            lock.lock(); out[i] = print; lock.unlock()
        }
        return out
    }

    /// A small copy of the picture is analysed, which is much faster than the full image and just as good for this.
    static func featurePrint(_ url: URL) -> VNFeaturePrintObservation? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 448,
              ] as CFDictionary) else { return nil }
        let request = VNGenerateImageFeaturePrintRequest()
        request.imageCropAndScaleOption = .scaleFill
        do { try VNImageRequestHandler(cgImage: thumb, options: [:]).perform([request]) } catch { return nil }
        return request.results?.first
    }
}
