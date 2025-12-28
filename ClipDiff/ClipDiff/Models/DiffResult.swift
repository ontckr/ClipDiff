//
//  DiffResult.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import Foundation

/// Represents the type of change detected in a diff operation.
enum DiffType: Equatable, Hashable {
    /// Line was added (exists only in the new text)
    case added
    /// Line was removed (exists only in the old text)
    case removed
    /// Line was modified (exists in both but with different content)
    case modified
    /// Line is unchanged (for context display)
    case unchanged
}

/// Represents a single difference found between two texts.
/// Used to display individual line changes in the diff detail view.
struct DiffResult: Identifiable, Equatable, Hashable {
    /// Unique identifier for this diff result
    let id: UUID
    /// The type of change (added, removed, modified, unchanged)
    let type: DiffType
    /// Line number in the old text (nil for added lines)
    let oldLineNumber: Int?
    /// Line number in the new text (nil for removed lines)
    let newLineNumber: Int?
    /// The original line content (nil for added lines)
    let oldValue: String?
    /// The new line content (nil for removed lines)
    let newValue: String?
    
    init(
        id: UUID = UUID(),
        type: DiffType,
        oldLineNumber: Int? = nil,
        newLineNumber: Int? = nil,
        oldValue: String? = nil,
        newValue: String? = nil
    ) {
        self.id = id
        self.type = type
        self.oldLineNumber = oldLineNumber
        self.newLineNumber = newLineNumber
        self.oldValue = oldValue
        self.newValue = newValue
    }
}

/// Summary of the diff operation results.
struct DiffSummary: Equatable {
    /// Total number of differences found (added + removed + modified)
    let totalDifferences: Int
    /// Number of lines added
    let addedCount: Int
    /// Number of lines removed
    let removedCount: Int
    /// Number of lines modified
    let modifiedCount: Int
    /// Whether any differences were found
    var hasDifferences: Bool { totalDifferences > 0 }
}

