//
//  RMBTTestExportCell.swift
//  RMBT
//
//  Created by Jiri Urbasek on 3/13/24.
//  Copyright © 2024 appscape gmbh. All rights reserved.
//

import UIKit

protocol TestExporting {
    func exportPDF(openTestUUIDs: [String]) async throws -> URL
    func exportXLSX(openTestUUIDs: [String]) async throws -> URL
    func exportCSV(openTestUUIDs: [String]) async throws -> URL
}

class RMBTTestExportCell: UITableViewCell {
    enum Failure: Error {
        case missingOpenTestUUID
        case exportError(Error)
    }

    static let ID = "RMBTTestExportCell"

    @IBOutlet weak var pdfButton: UIButton!
    @IBOutlet weak var xlsxButton: UIButton!
    @IBOutlet weak var csvButton: UIButton!

    private var openTestUUIDs: [String] = []
    private let exportService: TestExporting = RMBTControlServer.shared
    private var onExportedPDFFile: ((URL) -> Void)?
    private var onExportedXLSXFile: ((URL) -> Void)?
    private var onExportedCSVFile: ((URL) -> Void)?
    private var onFailure: ((Failure) -> Void)?

    func configure(
        with openTestUUIDs: [String],
        onExportedPDFFile: @escaping ((URL) -> Void),
        onExportedXLSXFile: @escaping  ((URL) -> Void),
        onExportedCSVFile: @escaping ((URL) -> Void),
        onFailure: ((Failure) -> Void)?
    ) {
        self.openTestUUIDs = openTestUUIDs
        self.onExportedPDFFile = onExportedPDFFile
        self.onExportedXLSXFile = onExportedXLSXFile
        self.onExportedCSVFile = onExportedCSVFile
        self.onFailure = onFailure
    }

    override func prepareForReuse() {
        configureButtons()
    }

    override func awakeFromNib() {
        configureButtons()
    }

    private func configureButtons() {
        [(pdfButton, "pdf"), (xlsxButton, "xlsx"), (csvButton, "csv")].forEach {
            $0.0.applyExportStyle(format: $0.1)
        }
    }

    @IBAction func pdfButtonTouched(_ sender: UIButton) {
        guard !openTestUUIDs.isEmpty else {
            onFailure?(.missingOpenTestUUID)
            return
        }
        let title = sender.showActivity()

        Task { @MainActor in
            do {
                let pdf = try await exportService.exportPDF(openTestUUIDs: openTestUUIDs)
                onExportedPDFFile?(pdf)
            } catch {
                onFailure?(.exportError(error))
            }
            sender.hideActivity(title: title)
        }
    }

    @IBAction func xlsxButtonTouched(_ sender: UIButton) {
        guard !openTestUUIDs.isEmpty else {
            onFailure?(.missingOpenTestUUID)
            return
        }
        let title = sender.showActivity()

        Task { @MainActor in
            do {
                let pdf = try await exportService.exportXLSX(openTestUUIDs: openTestUUIDs)
                onExportedXLSXFile?(pdf)
            } catch {
                onFailure?(.exportError(error))
            }
            sender.hideActivity(title: title)
        }
    }

    @IBAction func csvButtonTouched(_ sender: UIButton) {
        guard !openTestUUIDs.isEmpty else {
            onFailure?(.missingOpenTestUUID)
            return
        }
        let title = sender.showActivity()

        Task { @MainActor in
            do {
                let pdf = try await exportService.exportCSV(openTestUUIDs: openTestUUIDs)
                onExportedCSVFile?(pdf)
            } catch {
                onFailure?(.exportError(error))
            }
            sender.hideActivity(title: title)
        }
    }
}

private extension UIButton {
    func showActivity() -> String? {
        configuration?.showsActivityIndicator = true
        let title = configuration?.title
        configuration?.title = nil

        return title
    }

    func hideActivity(title: String?) {
        configuration?.showsActivityIndicator = false
        configuration?.title = title
    }
}

extension RMBTControlServer: TestExporting {
    func exportPDF(openTestUUIDs: [String]) async throws -> URL {
        try await getTestExport(into: .pdf, openTestUUIDs: openTestUUIDs)
    }

    func exportXLSX(openTestUUIDs: [String]) async throws -> URL {
        try await getTestExport(into: .xlsx, openTestUUIDs: openTestUUIDs)
    }

    func exportCSV(openTestUUIDs: [String]) async throws -> URL {
        try await getTestExport(into: .csv, openTestUUIDs: openTestUUIDs)
    }
}
