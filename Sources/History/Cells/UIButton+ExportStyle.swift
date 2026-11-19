//
//  UIButton+ExportStyle.swift
//  RMBT
//

import UIKit

extension UIButton {
    private static let exportTint = UIColor(named: "tintColor")

    /// Styles a file-export button ("pdf", "xlsx", "csv") — shared by the test-detail Export section and the
    /// certified-loop header, so both look identical.
    func applyExportStyle(format: String) {
        configuration?.background.backgroundColor = .clear
        configuration?.background.strokeColor = Self.exportTint
        tintColor = Self.exportTint
        configuration?.showsActivityIndicator = false
        configuration?.imagePadding = 4
        configuration?.contentInsets = .init(top: 4, leading: 8, bottom: 4, trailing: 8)
        configuration?.title = format.uppercased()
        configuration?.image = .init(named: "filetype-\(format)-icon")
        accessibilityLabel = NSLocalizedString("Export data", comment: "") + " \(format)"
    }
}
