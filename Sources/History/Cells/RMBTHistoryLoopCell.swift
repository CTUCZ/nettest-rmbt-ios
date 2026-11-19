//
//  RMBTHistoryLoopCell.swift
//  RMBT
//
//  Created by Polina Gurina on 12.11.2021.
//  Copyright © 2021 appscape gmbh. All rights reserved.
//

import UIKit

class RMBTHistoryLoopCell: UITableViewHeaderFooterView {
    static let ID = "RMBTHistoryLoopCell"
    
    var onExpand: (()->Void)?
    /// Called when the PDF button (certified loops only) is tapped.
    var onPDFTap: (()->Void)?
    
    @IBOutlet weak var typeImageView: UIImageView!
    @IBOutlet weak var dateLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var pointsLabel: UILabel!
    @IBOutlet weak var expandButton: UIButton!
    @IBOutlet weak var pdfButton: UIButton!
    @IBOutlet weak var stackView: UIStackView!
    @IBOutlet weak var topBorder: UIView!
    @IBOutlet weak var bottomBorder: UIView!
    
    private var expanded = false
    
    @IBAction func expand(_ sender: UIButton) {
        UIView.animate(withDuration: 0.2) {
            self.expandButton.imageView!.transform = self.expandButton.imageView!.transform.rotated(by: .pi)
            self.expanded = !self.expanded
            if self.expanded {
                self.expandButton.accessibilityLabel = .expandButtonExpanded
            } else {
                self.expandButton.accessibilityLabel = .expandButtonCollapsed
            }
            self.layoutIfNeeded()
        }
        onExpand?()
    }
    
    @IBAction func pdfButtonTouched(_ sender: UIButton) {
        onPDFTap?()
    }

    /// Shows/hides the PDF button; while `loading` it shows a spinner (repeated taps are ignored by the controller).
    func setPDFButton(visible: Bool, loading: Bool) {
        pdfButton.isHidden = !visible
        pdfButton.configuration?.showsActivityIndicator = loading
        pdfButton.configuration?.title = loading ? nil : "PDF"
    }

    /// Sets the chevron to match the real expansion state (recycled headers keep their previous rotation).
    func setExpanded(_ isExpanded: Bool) {
        expanded = isExpanded
        expandButton.imageView?.transform = isExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        expandButton.accessibilityLabel = isExpanded ? .expandButtonExpanded : .expandButtonCollapsed
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onPDFTap = nil
        setPDFButton(visible: false, loading: false)
    }

    override func awakeFromNib() {
        super.awakeFromNib()
        
        pdfButton.applyExportStyle(format: "pdf")
        applyCompactPDFStyle()
        pdfButton.isHidden = true
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(expand(_:)))
        tapGesture.delegate = self
        self.stackView.addGestureRecognizer(tapGesture)
        self.expandButton.accessibilityLabel = .expandButtonCollapsed
    }
    
    /// The header button is ~20% smaller than the 90×38 export buttons of the test detail.
    private func applyCompactPDFStyle() {
        let iconSize = CGSize(width: 19, height: 19)
        if let icon = pdfButton.configuration?.image {
            pdfButton.configuration?.image = UIGraphicsImageRenderer(size: iconSize).image { _ in
                icon.draw(in: CGRect(origin: .zero, size: iconSize))
            }.withRenderingMode(.alwaysTemplate)
        }
        pdfButton.configuration?.imagePadding = 3
        pdfButton.configuration?.contentInsets = .init(top: 3, leading: 6, bottom: 3, trailing: 6)
        pdfButton.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
            var attributes = $0
            attributes.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 14))
            return attributes
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        addSubview(topBorder)
        addSubview(bottomBorder)
    }
}

private extension String {
    static let expandButtonExpanded = NSLocalizedString("Collapse results", comment: "")
    static let expandButtonCollapsed = NSLocalizedString("Expand results", comment: "")
}

extension RMBTHistoryLoopCell: UIGestureRecognizerDelegate {
    /// Header taps expand/collapse, but taps on the PDF button must reach the button only.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        touch.view !== pdfButton
    }
}
