import Testing
import Foundation
import ObjectMapper
@testable import RMBT

@Suite("Certified history")
struct CertifiedHistoryTests {

    // MARK: - Mapping

    @Suite("Mapping")
    struct Mapping {
        @Test("WHEN a history record has cert_mode true THEN HistoryItem.certMode is true")
        func certModeTrueIsMapped() {
            let item = makeItem(certMode: true)

            #expect(item.certMode == true)
        }

        @Test("WHEN a history record has no cert_mode THEN HistoryItem.certMode is nil")
        func missingCertModeIsNil() {
            let item = makeItem(certMode: nil)

            #expect(item.certMode == nil)
        }

        @Test("WHEN the history response is mapped like the screen does THEN cert_mode survives into RMBTHistoryResult")
        func certModeSurvivesFullMappingPath() throws {
            let json: [String: Any] = [
                "history": [
                    makeRecordJSON(testUUID: "t-cert", loopUUID: "L1", certMode: true),
                    makeRecordJSON(testUUID: "t-plain", loopUUID: nil, certMode: false)
                ],
                "error": []
            ]
            let response = try #require(Mapper<HistoryWithFiltersResponse>().map(JSON: json))

            let results = response.records.map { RMBTHistoryResult(response: $0.json()) }

            #expect(results.map(\.isCertMode) == [true, false])
            #expect(results.first?.loopUuid == "L1")
        }

        @Test("WHEN a result is built without cert_mode THEN it is not certified")
        func missingCertModeIsNotCertified() {
            let result = makeResult(certMode: nil)

            #expect(result.isCertMode == false)
        }
    }

    // MARK: - Loop result

    @Suite("RMBTHistoryLoopResult")
    struct LoopResult {
        @Test("WHEN any result of the loop is certified THEN the loop is certified")
        func anyCertifiedResultMakesLoopCertified() {
            let loop = makeLoop(certModes: [false, true, false])

            #expect(loop.isCertified)
        }

        @Test("WHEN no result of the loop is certified THEN the loop is not certified")
        func noCertifiedResultMeansPlainLoop() {
            let loop = makeLoop(certModes: [false, false])

            #expect(loop.isCertified == false)
        }

        @Test("WHEN a loop is certified THEN certifiedLoopUuid is the records' loop_uuid")
        func certifiedLoopUuidIsRecordLoopUuid() {
            let loop = makeLoop(loopUUID: "L-abc", certModes: [true, true])

            #expect(loop.certifiedLoopUuid == "L-abc")
        }

        @Test("WHEN a certified record has no loop_uuid THEN certifiedLoopUuid is nil (never the test uuid fallback)")
        func certifiedWithoutLoopUuidHasNoExportId() {
            let loop = makeLoop(loopUUID: nil, certModes: [true])

            #expect(loop.certifiedLoopUuid == nil)
            #expect(loop.loopUuid == loop.loopResults.first?.uuid)
        }

        @Test("WHEN a loop is not certified THEN certifiedLoopUuid is nil")
        func plainLoopHasNoExportId() {
            let loop = makeLoop(loopUUID: "L-abc", certModes: [false, false])

            #expect(loop.certifiedLoopUuid == nil)
        }

        @Test("WHEN a loop is certified and has a single result THEN it shows a header")
        func certifiedSingleResultShowsHeader() {
            #expect(makeLoop(certModes: [true]).showsHeader)
        }

        @Test("WHEN a loop is plain and has a single result THEN it shows no header")
        func plainSingleResultShowsNoHeader() {
            #expect(makeLoop(certModes: [false]).showsHeader == false)
        }

        @Test("WHEN a plain loop has several results THEN it shows a header")
        func plainMultiResultShowsHeader() {
            #expect(makeLoop(certModes: [false, false]).showsHeader)
        }

        @Test("WHEN the loop is a coverage series THEN it is never certified")
        func coverageSeriesIsNeverCertified() throws {
            let item = try #require(Mapper<HistoryItem>().map(JSON: makeRecordJSON(testUUID: "c1", loopUUID: "L-cov", certMode: nil)))
            let loop = RMBTHistoryLoopResult(from: [RMBTHistoryCoverageResult(historyItem: item)])

            #expect(loop.isCertified == false)
        }
    }
}

// MARK: - Factories

private func makeRecordJSON(testUUID: String, loopUUID: String?, certMode: Bool?) -> [String: Any] {
    var json: [String: Any] = [
        "test_uuid": testUUID,
        "open_test_uuid": "O" + testUUID,
        "time": 1785826809173,
        "time_string": "4. 8. 2026 9:00:09",
        "speed_upload": "4,8",
        "speed_download": "5,24",
        "ping": "18,6",
        "ping_shortest": "18,6",
        "model": "Sony Xperia 1 V",
        "network_type": "4G/5G",
        "speed_upload_classification": 2,
        "speed_download_classification": 2,
        "ping_classification": 3,
        "ping_shortest_classification": 3
    ]
    if let loopUUID { json["loop_uuid"] = loopUUID }
    if let certMode { json["cert_mode"] = certMode }
    return json
}

private func makeItem(certMode: Bool?) -> HistoryItem {
    Mapper<HistoryItem>().map(JSON: makeRecordJSON(testUUID: "t1", loopUUID: "L1", certMode: certMode))!
}

private func makeResult(testUUID: String = UUID().uuidString, loopUUID: String? = nil, certMode: Bool?) -> RMBTHistoryResult {
    RMBTHistoryResult(response: makeRecordJSON(testUUID: testUUID, loopUUID: loopUUID, certMode: certMode))
}

private func makeLoop(loopUUID: String? = "L-default", certModes: [Bool]) -> RMBTHistoryLoopResult {
    RMBTHistoryLoopResult(from: certModes.map { makeResult(loopUUID: loopUUID, certMode: $0) })
}
