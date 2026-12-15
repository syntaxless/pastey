import Foundation

struct UploadResult {
    let links: [String]
}

struct UploadFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Sends files to share.php in one multipart request (several photos become a
/// gallery on the server). The body is written to a temp file and streamed, so
/// big videos don't sit in memory.
final class Uploader: NSObject, URLSessionTaskDelegate {
    private var session: URLSession!
    var onProgress: ((Double) -> Void)?

    override init() {
        super.init()
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 600
        cfg.timeoutIntervalForResource = 6 * 3600
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }

    func upload(_ files: [URL]) async throws -> UploadResult {
        guard let url = Config.uploadURL, let key = Config.key else {
            throw UploadFailure(message: "Set the upload address and key first.")
        }
        let boundary = "pastey-" + UUID().uuidString
        let body = FileManager.default.temporaryDirectory.appendingPathComponent("pastey-\(UUID().uuidString).body")
        defer { try? FileManager.default.removeItem(at: body) }
        try buildBody(files: files, boundary: boundary, to: body)

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue(key, forHTTPHeaderField: "X-Pastey-Key")

        let (data, resp) = try await session.upload(for: req, fromFile: body)
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw UploadFailure(message: text.isEmpty ? "The server answered \(code)." : text)
        }
        let links = text.split(separator: "\n").map(String.init).filter { $0.hasPrefix("http") }
        guard !links.isEmpty else { throw UploadFailure(message: text.isEmpty ? "No link came back." : text) }
        return UploadResult(links: links)
    }

    private func buildBody(files: [URL], boundary: String, to dest: URL) throws {
        FileManager.default.createFile(atPath: dest.path, contents: nil)
        let out = try FileHandle(forWritingTo: dest)
        defer { try? out.close() }
        for (i, f) in files.enumerated() {
            let name = f.lastPathComponent.replacingOccurrences(of: "\"", with: "_")
            let head = "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\(i)\"; filename=\"\(name)\"\r\nContent-Type: application/octet-stream\r\n\r\n"
            try out.write(contentsOf: Data(head.utf8))
            let input = try FileHandle(forReadingFrom: f)
            defer { try? input.close() }
            while let chunk = try input.read(upToCount: 4 << 20), !chunk.isEmpty {
                try out.write(contentsOf: chunk)
            }
            try out.write(contentsOf: Data("\r\n".utf8))
        }
        try out.write(contentsOf: Data("--\(boundary)--\r\n".utf8))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                    totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        onProgress?(Double(totalBytesSent) / Double(totalBytesExpectedToSend))
    }
}
