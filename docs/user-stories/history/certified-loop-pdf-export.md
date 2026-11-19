## Certified measurement in history, with PDF export

```gherkin
Feature: Viewing a certified measurement in history and downloading its PDF report

  As a user who ran a certified measurement on the web or in the Android app and
  synced the results to this device,
  I want history to show it as a certified measurement and let me download its PDF report,
  so that I can keep or share the official result.

  A certified measurement is a loop whose history records carry cert_mode = true.
  All its tests share one loop_uuid. The iOS app cannot start certified measurements.

  Scenario: A certified loop is labelled as certified
    Given history contains several tests with the same loop_uuid and cert_mode = true
    When I open the history list
    Then they are grouped under one header labelled "Certified measurement"
    And the header shows a PDF button next to the expand control

  Scenario: A regular loop is unchanged
    Given history contains several tests with the same loop_uuid and cert_mode = false
    When I open the history list
    Then the header is labelled "Loop mode" and has no PDF button

  Scenario: A certified loop with a single test still has a header
    Given history contains exactly one test with a loop_uuid and cert_mode = true
    When I open the history list
    Then I see the "Certified measurement" header with the PDF button
    And the test row is collapsed until I expand the header

  Scenario: A certified record without loop_uuid has no PDF button
    Given a history record has cert_mode = true but no loop_uuid
    Then it is shown with a certified header but without a PDF button

  Scenario: Downloading the PDF
    Given a certified loop header
    When I tap the PDF button
    Then the button shows a spinner and further taps are ignored until the download finishes
    And the app requests <statistic server>/export/pdf/<cs|en>?mobile=y&loop_uuid=<loop_uuid>
    And when the download succeeds the PDF opens in the file preview (share / save)

  Scenario: The download fails
    Given a certified loop header
    When the server answers with an error status or the network fails
    Then I see the "Export data" alert with the error
    And I stay on the history list

  Scenario: Leaving the list while the PDF is downloading
    Given a PDF download is in progress
    When I navigate to another screen before it finishes
    Then the spinner stops and nothing is presented over the other screen

  Scenario: A PDF that arrives while another screen or alert is showing
    Given a PDF download finishes while a preview, alert or another screen is on top
    Then nothing is presented and the downloaded file is deleted

  Scenario: Expansion state of loops
    Given I expanded a loop in the history list
    When I switch tabs and come back
    Then the loop is still expanded
    And a pull-to-refresh collapses all loops

  Scenario: PDF language
    Given the app language is Czech
    Then the PDF is requested in Czech
    And for any other language it is requested in English
```

## Notes

- Detection: `HistoryItem.certMode` (`cert_mode`, Bool) -> `RMBTHistoryResult.isCertMode`;
  `RMBTHistoryLoopResult.isCertified` is true if any result is certified.
- Header visibility: `RMBTHistoryLoopResult.showsHeader` (more than one result, or certified).
- Export: `CertifiedLoopPDFExporter` (GET, status check, file moved to a unique temp folder),
  triggered from `RMBTHistoryIndexViewController`, button in `RMBTHistoryLoopCell`.
- Label: `title_certified_mode` (cs: "Certifikované měření").

## References
- Sources/CertifiedLoopPDFExporter.swift
- Sources/History/RMBTHistoryIndexViewController.swift
- Sources/History/Cells/RMBTHistoryLoopCell.swift
