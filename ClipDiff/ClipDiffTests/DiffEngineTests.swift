//
//  DiffEngineTests.swift
//  ClipDiffTests
//
//  Created by Onat Çakır on 28.12.2025.
//

import XCTest
@testable import ClipDiff

/// Comprehensive unit tests for the DiffEngine class.
///
/// These tests cover:
/// - Edge cases (empty texts, identical texts)
/// - Basic operations (add, remove, modify)
/// - Complex scenarios (mixed changes)
/// - Performance with large texts
final class DiffEngineTests: XCTestCase {
    
    // MARK: - Properties
    
    private var sut: DiffEngine!
    
    // MARK: - Setup & Teardown
    
    override func setUp() {
        super.setUp()
        sut = DiffEngine()
    }
    
    override func tearDown() {
        sut = nil
        super.tearDown()
    }
    
    // MARK: - Empty Text Tests
    
    func testEmptyTexts_ReturnsEmptyResults() {
        // Given
        let oldText = ""
        let newText = ""
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        XCTAssertTrue(results.isEmpty, "Empty texts should produce no diff results")
    }
    
    func testOldTextEmpty_AllLinesAdded() {
        // Given
        let oldText = ""
        let newText = "Line 1\nLine 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertEqual(results.count, 3, "Should have 3 added lines")
        XCTAssertTrue(results.allSatisfy { $0.type == .added }, "All lines should be marked as added")
        XCTAssertEqual(summary.addedCount, 3)
        XCTAssertEqual(summary.removedCount, 0)
        XCTAssertEqual(summary.modifiedCount, 0)
    }
    
    func testNewTextEmpty_AllLinesRemoved() {
        // Given
        let oldText = "Line 1\nLine 2\nLine 3"
        let newText = ""
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertEqual(results.count, 3, "Should have 3 removed lines")
        XCTAssertTrue(results.allSatisfy { $0.type == .removed }, "All lines should be marked as removed")
        XCTAssertEqual(summary.addedCount, 0)
        XCTAssertEqual(summary.removedCount, 3)
        XCTAssertEqual(summary.modifiedCount, 0)
    }
    
    // MARK: - Identical Texts Tests
    
    func testIdenticalTexts_AllLinesUnchanged() {
        // Given
        let text = "Line 1\nLine 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: text, newText: text)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertEqual(results.count, 3, "Should have 3 unchanged lines")
        XCTAssertTrue(results.allSatisfy { $0.type == .unchanged }, "All lines should be marked as unchanged")
        XCTAssertFalse(summary.hasDifferences, "Should report no differences")
    }
    
    func testIdenticalSingleLine_Unchanged() {
        // Given
        let text = "Single line of text"
        
        // When
        let results = sut.diff(oldText: text, newText: text)
        
        // Then
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.type, .unchanged)
    }
    
    // MARK: - Completely Different Texts Tests
    
    func testCompletelyDifferentTexts_AllLinesChanged() {
        // Given
        let oldText = "Alpha\nBeta\nGamma"
        let newText = "One\nTwo\nThree"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertTrue(summary.hasDifferences, "Should report differences")
        
        // All old lines should be removed
        let removedLines = results.filter { $0.type == .removed }
        XCTAssertEqual(removedLines.count, 3)
        
        // All new lines should be added
        let addedLines = results.filter { $0.type == .added }
        XCTAssertEqual(addedLines.count, 3)
    }
    
    // MARK: - Line Added Tests
    
    func testSingleLineAdded_AtEnd() {
        // Given
        let oldText = "Line 1\nLine 2"
        let newText = "Line 1\nLine 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        let addedLines = results.filter { $0.type == .added }
        XCTAssertEqual(addedLines.count, 1)
        XCTAssertEqual(addedLines.first?.newValue, "Line 3")
    }
    
    func testSingleLineAdded_AtBeginning() {
        // Given
        let oldText = "Line 2\nLine 3"
        let newText = "Line 1\nLine 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        let addedLines = results.filter { $0.type == .added }
        XCTAssertEqual(addedLines.count, 1)
        XCTAssertEqual(addedLines.first?.newValue, "Line 1")
    }
    
    func testSingleLineAdded_InMiddle() {
        // Given
        let oldText = "Line 1\nLine 3"
        let newText = "Line 1\nLine 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        let addedLines = results.filter { $0.type == .added }
        XCTAssertEqual(addedLines.count, 1)
        XCTAssertEqual(addedLines.first?.newValue, "Line 2")
    }
    
    func testMultipleLinesAdded() {
        // Given
        let oldText = "A\nD"
        let newText = "A\nB\nC\nD"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertEqual(summary.addedCount, 2)
        
        let addedValues = results.filter { $0.type == .added }.compactMap { $0.newValue }
        XCTAssertTrue(addedValues.contains("B"))
        XCTAssertTrue(addedValues.contains("C"))
    }
    
    // MARK: - Line Removed Tests
    
    func testSingleLineRemoved_AtEnd() {
        // Given
        let oldText = "Line 1\nLine 2\nLine 3"
        let newText = "Line 1\nLine 2"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        let removedLines = results.filter { $0.type == .removed }
        XCTAssertEqual(removedLines.count, 1)
        XCTAssertEqual(removedLines.first?.oldValue, "Line 3")
    }
    
    func testSingleLineRemoved_AtBeginning() {
        // Given
        let oldText = "Line 1\nLine 2\nLine 3"
        let newText = "Line 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        let removedLines = results.filter { $0.type == .removed }
        XCTAssertEqual(removedLines.count, 1)
        XCTAssertEqual(removedLines.first?.oldValue, "Line 1")
    }
    
    func testSingleLineRemoved_InMiddle() {
        // Given
        let oldText = "Line 1\nLine 2\nLine 3"
        let newText = "Line 1\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        let removedLines = results.filter { $0.type == .removed }
        XCTAssertEqual(removedLines.count, 1)
        XCTAssertEqual(removedLines.first?.oldValue, "Line 2")
    }
    
    func testMultipleLinesRemoved() {
        // Given
        let oldText = "A\nB\nC\nD"
        let newText = "A\nD"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertEqual(summary.removedCount, 2)
        
        let removedValues = results.filter { $0.type == .removed }.compactMap { $0.oldValue }
        XCTAssertTrue(removedValues.contains("B"))
        XCTAssertTrue(removedValues.contains("C"))
    }
    
    // MARK: - Line Numbers Tests
    
    func testLineNumbers_Unchanged() {
        // Given
        let text = "Line 1\nLine 2\nLine 3"
        
        // When
        let results = sut.diff(oldText: text, newText: text)
        
        // Then
        for (index, result) in results.enumerated() {
            XCTAssertEqual(result.oldLineNumber, index + 1)
            XCTAssertEqual(result.newLineNumber, index + 1)
        }
    }
    
    func testLineNumbers_Added() {
        // Given
        let oldText = ""
        let newText = "Line 1\nLine 2"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        for (index, result) in results.enumerated() {
            XCTAssertNil(result.oldLineNumber, "Added lines should have nil oldLineNumber")
            XCTAssertEqual(result.newLineNumber, index + 1)
        }
    }
    
    func testLineNumbers_Removed() {
        // Given
        let oldText = "Line 1\nLine 2"
        let newText = ""
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then
        for (index, result) in results.enumerated() {
            XCTAssertEqual(result.oldLineNumber, index + 1)
            XCTAssertNil(result.newLineNumber, "Removed lines should have nil newLineNumber")
        }
    }
    
    // MARK: - Mixed Changes Tests
    
    func testMixedChanges_AddAndRemove() {
        // Given
        let oldText = "A\nB\nC"
        let newText = "A\nD\nC"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertTrue(summary.hasDifferences)
        XCTAssertGreaterThan(summary.totalDifferences, 0)
    }
    
    func testMixedChanges_MultipleOperations() {
        // Given
        let oldText = "Header\nOld Content 1\nOld Content 2\nFooter"
        let newText = "Header\nNew Content\nFooter\nExtra Line"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertTrue(summary.hasDifferences)
        
        // Verify unchanged lines
        let unchangedLines = results.filter { $0.type == .unchanged }
        let unchangedValues = unchangedLines.compactMap { $0.oldValue }
        XCTAssertTrue(unchangedValues.contains("Header"))
        XCTAssertTrue(unchangedValues.contains("Footer"))
    }
    
    // MARK: - Edge Cases
    
    func testWhitespaceOnlyLines() {
        // Given
        let oldText = "Line 1\n   \nLine 3"
        let newText = "Line 1\n\t\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then - The whitespace lines are different
        XCTAssertTrue(results.contains { $0.type != .unchanged })
    }
    
    func testEmptyLines() {
        // Given
        let oldText = "Line 1\n\nLine 3"
        let newText = "Line 1\n\nLine 3"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        
        // Then - Should match including empty line
        XCTAssertTrue(results.allSatisfy { $0.type == .unchanged })
    }
    
    func testSingleCharacterDifference() {
        // Given
        let oldText = "Hello World"
        let newText = "Hello World!"
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertTrue(summary.hasDifferences)
    }
    
    // MARK: - Summary Tests
    
    func testComputeSummary_EmptyTexts() {
        // Given
        let oldText = ""
        let newText = ""
        
        // When
        let summary = sut.computeSummary(oldText: oldText, newText: newText)
        
        // Then
        XCTAssertEqual(summary.totalDifferences, 0)
        XCTAssertFalse(summary.hasDifferences)
    }
    
    func testComputeSummary_WithDifferences() {
        // Given
        let oldText = "A\nB\nC"
        let newText = "A\nX\nY\nZ"
        
        // When
        let summary = sut.computeSummary(oldText: oldText, newText: newText)
        
        // Then
        XCTAssertTrue(summary.hasDifferences)
        XCTAssertEqual(summary.totalDifferences, summary.addedCount + summary.removedCount + summary.modifiedCount)
    }
    
    // MARK: - Performance Tests
    
    func testPerformance_LargeText() {
        // Given - Generate large texts
        let lineCount = 1000
        let oldLines = (0..<lineCount).map { "Line \($0): Original content" }
        let newLines = (0..<lineCount).map { index -> String in
            // Modify every 10th line
            if index % 10 == 0 {
                return "Line \(index): Modified content"
            }
            return "Line \(index): Original content"
        }
        
        let oldText = oldLines.joined(separator: "\n")
        let newText = newLines.joined(separator: "\n")
        
        // When/Then - Measure performance
        measure {
            _ = sut.diff(oldText: oldText, newText: newText)
        }
    }
    
    func testPerformance_IdenticalLargeText() {
        // Given
        let lineCount = 5000
        let lines = (0..<lineCount).map { "Line \($0): Some content here" }
        let text = lines.joined(separator: "\n")
        
        // When/Then - Fast path should be very quick
        measure {
            _ = sut.diff(oldText: text, newText: text)
        }
    }
    
    func testPerformance_CompletelyDifferentText() {
        // Given - Worst case scenario
        let lineCount = 500
        let oldLines = (0..<lineCount).map { "Old line \($0)" }
        let newLines = (0..<lineCount).map { "New line \($0)" }
        
        let oldText = oldLines.joined(separator: "\n")
        let newText = newLines.joined(separator: "\n")
        
        // When/Then
        measure {
            _ = sut.diff(oldText: oldText, newText: newText)
        }
    }
    
    // MARK: - Real World Scenarios
    
    func testRealWorld_CodeChange() {
        // Given - Simulating a code change
        let oldText = """
        func calculate(a: Int, b: Int) -> Int {
            return a + b
        }
        """
        
        let newText = """
        func calculate(a: Int, b: Int) -> Int {
            let result = a + b
            print("Result: \\(result)")
            return result
        }
        """
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertTrue(summary.hasDifferences)
        XCTAssertGreaterThan(summary.addedCount, 0)
    }
    
    func testRealWorld_ConfigChange() {
        // Given - Simulating a config file change
        let oldText = """
        debug=false
        port=8080
        host=localhost
        """
        
        let newText = """
        debug=true
        port=3000
        host=localhost
        """
        
        // When
        let results = sut.diff(oldText: oldText, newText: newText)
        let summary = sut.summarize(results: results)
        
        // Then
        XCTAssertTrue(summary.hasDifferences)
        
        // host=localhost should be unchanged
        let unchangedLines = results.filter { $0.type == .unchanged }
        XCTAssertTrue(unchangedLines.contains { $0.oldValue == "host=localhost" })
    }
}

