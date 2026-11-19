//
//  CertifiedLoopPDFExporter.swift
//  RMBT
//

import Foundation

/// Downloads the backend-generated PDF report of a certified measurement (one whole loop).
///
/// Request: `GET <statistic server>/export/pdf/<cs|en>?mobile=y&loop_uuid=<loop_uuid>`.
struct CertifiedLoopPDFExporter {
    typealias Download = (URLRequest) async throws -> (URL, URLResponse)

    /// A non-2xx answer; the description is the system-localized HTTP status text (no raw `-1011` in the alert).
    struct BadStatus: LocalizedError, Equatable {
        let statusCode: Int?
        var errorDescription: String? {
            statusCode.map { HTTPURLResponse.localizedString(forStatusCode: $0).localizedCapitalized } ?? "HTTP"
        }
    }

    let download: Download
    /// Fresh folder per export, so repeated exports never overwrite a file that is open in the preview.
    let makeUniqueDirectory: () -> URL

    init(
        download: @escaping Download = CertifiedLoopPDFExporter.liveDownload,
        makeUniqueDirectory: @escaping () -> URL = {
            FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        }
    ) {
        self.download = download
        self.makeUniqueDirectory = makeUniqueDirectory
    }

    static func makeRequest(baseURL: URL, loopUUID: String) -> URLRequest {
        let path = RMBTHelpers.RMBTLocalize(urlString: TestExportFormat.pdf.urlPath)
        let endpoint = baseURL.appending(path: path)
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "mobile", value: "y"),
            URLQueryItem(name: "loop_uuid", value: loopUUID)
        ]
        var request = URLRequest(url: components?.url ?? endpoint)
        request.httpMethod = "GET"
        return request
    }

    /// - Parameters:
    ///   - baseURL: statistic server snapshot taken by the caller; `nil` falls back to the default server.
    ///   - fileName: name of the resulting file (shown by the preview / share sheet).
    /// - Returns: URL of the downloaded PDF. Throws on transport errors, non-2xx answers and file-system errors.
    func exportPDF(loopUUID: String, baseURL: URL?, fileName: String) async throws -> URL {
        let request = Self.makeRequest(
            baseURL: baseURL ?? RMBTControlServer.fallbackStatisticServerURL,
            loopUUID: loopUUID
        )
        let (downloadedURL, response) = try await download(request)

        let status = (response as? HTTPURLResponse)?.statusCode
        guard let status, (200..<300).contains(status) else {
            try? FileManager.default.removeItem(at: downloadedURL)
            throw BadStatus(statusCode: status)
        }

        // The caller owns the downloaded file: move it into our own folder right away.
        let directory = makeUniqueDirectory()
        do {
            // Throws if it already exists, so the cleanup below only ever removes a folder created here.
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        } catch {
            try? FileManager.default.removeItem(at: downloadedURL)
            throw error
        }
        do {
            let destination = directory.appending(path: fileName)
            try FileManager.default.moveItem(at: downloadedURL, to: destination)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: downloadedURL)
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    /// Deletes an exported PDF that was never shown, together with its unique folder.
    static func discard(_ fileURL: URL) {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    @Sendable
    static func liveDownload(_ request: URLRequest) async throws -> (URL, URLResponse) {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 60
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        return try await session.download(for: request)
    }
}
