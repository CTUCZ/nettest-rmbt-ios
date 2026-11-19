import Testing
import Foundation
@testable import RMBT

@Suite("CertifiedLoopPDFExporter")
struct CertifiedLoopPDFExporterTests {

    @Suite("makeRequest")
    struct MakeRequest {
        private let baseURL = URL(string: "https://stat.example.com/RMBTStatisticServer")!

        @Test("WHEN building the request THEN it is a GET without body")
        func requestIsBodylessGET() {
            let request = CertifiedLoopPDFExporter.makeRequest(baseURL: baseURL, loopUUID: "L1")

            #expect(request.httpMethod == "GET")
            #expect(request.httpBody == nil)
        }

        @Test("WHEN building the request THEN the path is the statistic server's pdf export in cs or en")
        func pathIsLocalizedPDFExport() {
            let request = CertifiedLoopPDFExporter.makeRequest(baseURL: baseURL, loopUUID: "L1")
            let path = request.url?.path

            #expect(["/RMBTStatisticServer/export/pdf/cs", "/RMBTStatisticServer/export/pdf/en"].contains(path))
        }

        @Test("WHEN building the request THEN it carries mobile=y and the loop_uuid")
        func queryHasMobileAndLoopUUID() throws {
            let request = CertifiedLoopPDFExporter.makeRequest(baseURL: baseURL, loopUUID: "L4b9c47a2-1707")
            let url = try #require(request.url)
            let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)

            #expect(items.first(where: { $0.name == "mobile" })?.value == "y")
            #expect(items.first(where: { $0.name == "loop_uuid" })?.value == "L4b9c47a2-1707")
        }

        @Test("WHEN the loop uuid contains reserved characters THEN they are percent-encoded")
        func loopUUIDIsEncoded() {
            let request = CertifiedLoopPDFExporter.makeRequest(baseURL: baseURL, loopUUID: "a&b=c")

            #expect(request.url?.absoluteString.hasSuffix("loop_uuid=a%26b%3Dc") == true)
        }
    }

    @Suite("exportPDF")
    struct ExportPDF {
        @Test("WHEN the server answers 200 THEN the file is moved into the (created) unique folder with the given name")
        func successMovesFileIntoNewFolder() async throws {
            let (sut, spy) = makeSUT(statusCode: 200, body: "%PDF-1.4")

            defer { try? FileManager.default.removeItem(at: spy.uniqueDirectory) }
            let url = try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")

            #expect(url.lastPathComponent == "report.pdf")
            #expect(url.deletingLastPathComponent().path == spy.uniqueDirectory.path)
            #expect(try String(contentsOf: url, encoding: .utf8) == "%PDF-1.4")
            #expect(FileManager.default.fileExists(atPath: spy.downloadedFile.path) == false)
        }

        @Test("WHEN the server answers a non-2xx status THEN it throws BadStatus, creates no file and removes the download",
              arguments: [301, 404, 500])
        func badStatusThrows(statusCode: Int) async {
            let (sut, spy) = makeSUT(statusCode: statusCode, body: "<html>nope</html>")

            await #expect(throws: CertifiedLoopPDFExporter.BadStatus(statusCode: statusCode)) {
                try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")
            }
            #expect(FileManager.default.fileExists(atPath: spy.uniqueDirectory.path) == false)
            #expect(FileManager.default.fileExists(atPath: spy.downloadedFile.path) == false)
        }

        @Test("WHEN the answer is not an HTTP response THEN it throws BadStatus without a code")
        func nonHTTPResponseThrows() async throws {
            let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try Data("x".utf8).write(to: file)
            let sut = CertifiedLoopPDFExporter(
                download: { request in (file, URLResponse(url: request.url!, mimeType: nil, expectedContentLength: 1, textEncodingName: nil)) },
                makeUniqueDirectory: { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }
            )

            await #expect(throws: CertifiedLoopPDFExporter.BadStatus(statusCode: nil)) {
                try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")
            }
        }

        @Test("WHEN the status is bad THEN the error text is human readable")
        func badStatusDescriptionIsReadable() {
            let text = CertifiedLoopPDFExporter.BadStatus(statusCode: 404).errorDescription

            #expect(text?.isEmpty == false)
        }

        @Test("WHEN the transport fails THEN the error is rethrown")
        func transportErrorIsRethrown() async {
            let sut = CertifiedLoopPDFExporter(
                download: { _ in throw URLError(.notConnectedToInternet) },
                makeUniqueDirectory: { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }
            )

            await #expect(throws: URLError.self) {
                try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")
            }
        }

        @Test("WHEN the unique folder cannot be created THEN it throws instead of reporting success")
        func folderCreationFailureThrows() async throws {
            let blocker = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try Data().write(to: blocker) // a FILE where the parent folder must be
            let (sut, spy) = makeSUT(statusCode: 200, body: "x", uniqueDirectory: blocker.appending(path: "child"))

            await #expect(throws: (any Error).self) {
                try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")
            }
            #expect(FileManager.default.fileExists(atPath: spy.downloadedFile.path) == false)
        }

        @Test("WHEN moving the file fails THEN it throws and removes the folder it created")
        func moveFailureRemovesCreatedFolder() async {
            let missing = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            let response = HTTPURLResponse(url: URL(string: "https://example.com")!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            let sut = CertifiedLoopPDFExporter(download: { _ in (missing, response) }, makeUniqueDirectory: { directory })

            await #expect(throws: (any Error).self) {
                try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")
            }
            #expect(FileManager.default.fileExists(atPath: directory.path) == false)
        }

        @Test("WHEN the target folder already exists THEN it throws and leaves that folder untouched")
        func existingFolderIsNotDeleted() async throws {
            let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            defer { try? FileManager.default.removeItem(at: directory) }
            let (sut, _) = makeSUT(statusCode: 200, body: "x", uniqueDirectory: directory)

            await #expect(throws: (any Error).self) {
                try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")
            }
            #expect(FileManager.default.fileExists(atPath: directory.path))
        }

        @Test("WHEN an exported PDF is discarded THEN its file and unique folder are removed")
        func discardRemovesFileAndFolder() async throws {
            let (sut, spy) = makeSUT(statusCode: 200, body: "x")
            let url = try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "report.pdf")

            CertifiedLoopPDFExporter.discard(url)

            #expect(FileManager.default.fileExists(atPath: spy.uniqueDirectory.path) == false)
        }

        @Test("WHEN no base URL is given THEN the fallback statistic server is requested")
        func nilBaseURLUsesFallbackHost() async throws {
            let (sut, spy) = makeSUT(statusCode: 200, body: "x")
            defer { try? FileManager.default.removeItem(at: spy.uniqueDirectory) }

            _ = try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "r.pdf")

            #expect(spy.requests.first?.url?.host == RMBTControlServer.fallbackStatisticServerURL.host)
        }

        @Test("WHEN a base URL is given THEN that host is requested")
        func givenBaseURLIsUsed() async throws {
            let (sut, spy) = makeSUT(statusCode: 200, body: "x")
            defer { try? FileManager.default.removeItem(at: spy.uniqueDirectory) }

            _ = try await sut.exportPDF(loopUUID: "L1", baseURL: URL(string: "https://custom.example.org/RMBTStatisticServer"), fileName: "r.pdf")

            #expect(spy.requests.first?.url?.host == "custom.example.org")
        }

        @Test("WHEN exporting twice THEN the two files land in different folders")
        func eachExportUsesItsOwnFolder() async throws {
            let sut = CertifiedLoopPDFExporter(
                download: { _ in try makeDownload(statusCode: 200, body: "x").result },
                makeUniqueDirectory: { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }
            )

            let first = try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "r.pdf")
            let second = try await sut.exportPDF(loopUUID: "L1", baseURL: nil, fileName: "r.pdf")

            #expect(first != second)
        }
    }
}

// MARK: - Test doubles / factories

private final class DownloadSpy: @unchecked Sendable {
    var requests: [URLRequest] = []
    let uniqueDirectory: URL
    var downloadedFile: URL = URL(fileURLWithPath: "/dev/null")

    init(uniqueDirectory: URL) { self.uniqueDirectory = uniqueDirectory }
}

private func makeDownload(statusCode: Int, body: String) throws -> (result: (URL, URLResponse), file: URL) {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".tmp")
    try Data(body.utf8).write(to: file)
    let response = HTTPURLResponse(url: URL(string: "https://example.com")!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
    return ((file, response), file)
}

private func makeSUT(
    statusCode: Int,
    body: String,
    uniqueDirectory: URL = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
) -> (CertifiedLoopPDFExporter, DownloadSpy) {
    let spy = DownloadSpy(uniqueDirectory: uniqueDirectory)
    let sut = CertifiedLoopPDFExporter(
        download: { request in
            spy.requests.append(request)
            let download = try makeDownload(statusCode: statusCode, body: body)
            spy.downloadedFile = download.file
            return download.result
        },
        makeUniqueDirectory: { uniqueDirectory }
    )
    return (sut, spy)
}
