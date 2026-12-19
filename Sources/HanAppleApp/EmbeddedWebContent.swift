import CryptoKit
import Foundation

/// Prepares the embedded single-file web app for WKWebView.
///
/// The HTML is shipped as `index-html.gz` inside the app bundle. On first
/// launch (or when `contentVersion` changes) it is decompressed into
/// `Documents/WebContent/index.html`, verified by byte count and SHA-256,
/// and then loaded through a file URL. WKWebView's persistent website data
/// store keeps localStorage/IndexedDB progress across launches.
enum EmbeddedWebContent {
    static let contentVersion = "v51-2026-12-18"
    static let expectedByteCount = 44_368_629
    static let expectedSHA256 = "fafa70b6596f70642fa3fa90a914cd43b24c0a38efea3a0c1fdfa74885e37784"

    private static let zOK: Int32 = 0
    private static let zStreamEnd: Int32 = 1
    private static let zNoFlush: Int32 = 0

    static func prepareIndexHTML() throws -> URL {
        let fileManager = FileManager.default
        let documents = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = documents.appendingPathComponent("WebContent", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let indexURL = directory.appendingPathComponent("index.html")
        let markerURL = directory.appendingPathComponent("version.txt")

        if let marker = try? String(contentsOf: markerURL, encoding: .utf8),
           marker.trimmingCharacters(in: .whitespacesAndNewlines) == contentVersion,
           fileManager.fileExists(atPath: indexURL.path),
           (try? fileSize(indexURL)) == expectedByteCount {
            return indexURL
        }

        guard let resourceURL = Bundle.main.url(forResource: "index-html", withExtension: "gz", subdirectory: "Web")
            ?? Bundle.main.url(forResource: "index-html", withExtension: "gz") else {
            throw EmbeddedWebContentError.missingResource
        }

        let temporaryURL = directory.appendingPathComponent("index.html.tmp")
        try? fileManager.removeItem(at: temporaryURL)

        let result = try decompressGzip(from: resourceURL, to: temporaryURL)
        guard result.byteCount == expectedByteCount else {
            try? fileManager.removeItem(at: temporaryURL)
            throw EmbeddedWebContentError.unexpectedSize(result.byteCount)
        }
        guard result.sha256 == expectedSHA256 else {
            try? fileManager.removeItem(at: temporaryURL)
            throw EmbeddedWebContentError.checksumMismatch
        }

        if fileManager.fileExists(atPath: indexURL.path) {
            try fileManager.removeItem(at: indexURL)
        }
        try fileManager.moveItem(at: temporaryURL, to: indexURL)
        try contentVersion.write(to: markerURL, atomically: true, encoding: .utf8)
        return indexURL
    }

    private static func fileSize(_ url: URL) throws -> Int {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        return values.fileSize ?? -1
    }

    private static func decompressGzip(from source: URL, to destination: URL) throws -> (byteCount: Int, sha256: String) {
        let input = try Data(contentsOf: source, options: [.mappedIfSafe])
        guard !input.isEmpty else {
            throw EmbeddedWebContentError.emptyResource
        }

        guard FileManager.default.createFile(atPath: destination.path, contents: nil) else {
            throw EmbeddedWebContentError.cannotCreateOutput
        }
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var stream = z_stream()
        stream.zalloc = nil
        stream.zfree = nil
        stream.opaque = nil

        // Window bits 31 selects gzip decoding (header + CRC validation).
        let initStatus = inflateInit2_(&stream, 31, zlibVersion(), Int32(MemoryLayout<z_stream>.size))
        guard initStatus == zOK else {
            throw EmbeddedWebContentError.decompressionFailed(initStatus)
        }
        defer { inflateEnd(&stream) }

        var hasher = SHA256()
        var total = 0

        try input.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else {
                throw EmbeddedWebContentError.emptyResource
            }
            stream.next_in = UnsafeMutablePointer<UInt8>(mutating: baseAddress.assumingMemoryBound(to: UInt8.self))
            stream.avail_in = UInt32(input.count)

            var status: Int32 = zOK
            repeat {
                var chunk = [UInt8](repeating: 0, count: 256 * 1024)
                let produced = chunk.withUnsafeMutableBufferPointer { buffer -> Int in
                    stream.next_out = buffer.baseAddress
                    stream.avail_out = UInt32(buffer.count)
                    status = inflate(&stream, zNoFlush)
                    return buffer.count - Int(stream.avail_out)
                }

                if produced > 0 {
                    let data = Data(chunk.prefix(produced))
                    try handle.write(contentsOf: data)
                    hasher.update(data: data)
                    total += produced
                }

                if status == zStreamEnd {
                    break
                }
                guard status == zOK else {
                    throw EmbeddedWebContentError.decompressionFailed(status)
                }
                guard produced > 0 || stream.avail_in > 0 else {
                    throw EmbeddedWebContentError.truncatedResource
                }
            } while true
        }

        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return (total, digest)
    }
}

enum EmbeddedWebContentError: LocalizedError {
    case missingResource
    case emptyResource
    case cannotCreateOutput
    case truncatedResource
    case decompressionFailed(Int32)
    case unexpectedSize(Int)
    case checksumMismatch

    var errorDescription: String? {
        switch self {
        case .missingResource:
            return "应用内嵌页面资源缺失，请重新安装应用。"
        case .emptyResource:
            return "应用内嵌页面资源为空，请重新安装应用。"
        case .cannotCreateOutput:
            return "无法创建本地页面文件，请检查设备存储空间。"
        case .truncatedResource:
            return "应用内嵌页面不完整，请重新安装应用。"
        case .decompressionFailed(let status):
            return "页面解压失败（错误码 \(status)），请重新安装应用。"
        case .unexpectedSize(let size):
            return "页面大小校验失败（\(size) 字节），请重新安装应用。"
        case .checksumMismatch:
            return "页面完整性校验失败，请重新安装应用。"
        }
    }
}
