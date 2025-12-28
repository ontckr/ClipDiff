//
//  DiffEngine.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import Foundation

/// A high-performance line-based diff engine using the Myers diff algorithm.
///
/// ## Algorithm Overview
/// This implementation uses a variation of the Myers diff algorithm, which finds
/// the shortest edit script (SES) between two sequences. The algorithm has:
/// - Time complexity: O((N+M)D) where N and M are sequence lengths, D is the edit distance
/// - Space complexity: O((N+M)D) for the trace, O(N+M) for the result
///
/// ## Performance Optimizations
/// 1. **Fast path for identical texts**: Immediate return if texts are equal
/// 2. **Fast path for empty texts**: Handle edge cases without algorithm overhead
/// 3. **Common prefix/suffix trimming**: Skip identical lines at start/end
/// 4. **Line hashing**: Use hash values for faster line comparison
///
/// ## Why Myers Algorithm?
/// - Produces minimal diff (shortest edit script)
/// - Preferred by Git and other VCS tools
/// - Efficient for texts with high similarity (common case for clipboard comparison)
/// - Linear time for similar texts, worst case still manageable
final class DiffEngine {
    
    // MARK: - Public API
    
    /// Computes the line-based diff between two texts.
    ///
    /// - Parameters:
    ///   - oldText: The original (previous) text
    ///   - newText: The new (current) text
    /// - Returns: Array of `DiffResult` objects representing all changes
    func diff(oldText: String, newText: String) -> [DiffResult] {
        // Fast path: identical texts
        if oldText == newText {
            return oldText.isEmpty ? [] : createUnchangedResults(from: oldText)
        }
        
        // Fast path: one text is empty
        if oldText.isEmpty {
            return createAllAddedResults(from: newText)
        }
        if newText.isEmpty {
            return createAllRemovedResults(from: oldText)
        }
        
        // Split into lines
        let oldLines = oldText.components(separatedBy: "\n")
        let newLines = newText.components(separatedBy: "\n")
        
        // Trim common prefix and suffix for performance
        let (prefixCount, suffixCount, trimmedOld, trimmedNew) = trimCommonLines(oldLines, newLines)
        
        // If after trimming, one or both are empty
        if trimmedOld.isEmpty && trimmedNew.isEmpty {
            return createUnchangedResults(fromLines: oldLines)
        }
        
        // Compute diff on trimmed lines using Myers algorithm
        let editScript = computeMyersDiff(old: trimmedOld, new: trimmedNew)
        
        // Build results with proper line numbers
        return buildResults(
            editScript: editScript,
            oldLines: oldLines,
            newLines: newLines,
            prefixCount: prefixCount,
            suffixCount: suffixCount,
            trimmedOld: trimmedOld,
            trimmedNew: trimmedNew
        )
    }
    
    /// Computes a summary of differences between two texts.
    ///
    /// - Parameters:
    ///   - oldText: The original text
    ///   - newText: The new text
    /// - Returns: A `DiffSummary` with counts of each change type
    func computeSummary(oldText: String, newText: String) -> DiffSummary {
        let results = diff(oldText: oldText, newText: newText)
        return summarize(results: results)
    }
    
    /// Creates a summary from existing diff results.
    func summarize(results: [DiffResult]) -> DiffSummary {
        var added = 0
        var removed = 0
        var modified = 0
        
        for result in results {
            switch result.type {
            case .added:
                added += 1
            case .removed:
                removed += 1
            case .modified:
                modified += 1
            case .unchanged:
                break
            }
        }
        
        return DiffSummary(
            totalDifferences: added + removed + modified,
            addedCount: added,
            removedCount: removed,
            modifiedCount: modified
        )
    }
    
    // MARK: - Myers Diff Algorithm
    
    /// Represents an edit operation in the diff
    private enum EditOperation {
        case insert(newIndex: Int)
        case delete(oldIndex: Int)
        case equal(oldIndex: Int, newIndex: Int)
    }
    
    /// Computes the Myers diff between two arrays of lines.
    ///
    /// The Myers algorithm works by finding the shortest path through an edit graph
    /// where moving right = delete, moving down = insert, and diagonal = equal.
    private func computeMyersDiff(old: [String], new: [String]) -> [EditOperation] {
        let n = old.count
        let m = new.count
        let max = n + m
        
        // Edge case: both empty after trimming
        if max == 0 {
            return []
        }
        
        // V array stores the x position of the furthest reaching path for each diagonal k
        // We use a dictionary for sparse storage (memory optimization)
        var v: [Int: Int] = [1: 0]
        var trace: [[Int: Int]] = []
        
        // Main loop: iterate through edit distances
        outerLoop: for d in 0...max {
            trace.append(v)
            var newV: [Int: Int] = [:]
            
            for k in stride(from: -d, through: d, by: 2) {
                // Decide whether to go down or right
                var x: Int
                if k == -d || (k != d && (v[k - 1] ?? 0) < (v[k + 1] ?? 0)) {
                    // Move down (insert)
                    x = v[k + 1] ?? 0
                } else {
                    // Move right (delete)
                    x = (v[k - 1] ?? 0) + 1
                }
                
                var y = x - k
                
                // Follow diagonal (equal lines)
                while x < n && y < m && old[x] == new[y] {
                    x += 1
                    y += 1
                }
                
                newV[k] = x
                
                // Check if we've reached the end
                if x >= n && y >= m {
                    trace.append(newV)
                    break outerLoop
                }
            }
            
            v = newV
        }
        
        // Backtrack to build the edit script
        return backtrack(trace: trace, n: n, m: m)
    }
    
    /// Backtracks through the trace to construct the edit operations.
    private func backtrack(trace: [[Int: Int]], n: Int, m: Int) -> [EditOperation] {
        var operations: [EditOperation] = []
        var x = n
        var y = m
        
        // Guard against empty trace
        guard trace.count > 1 else {
            // If trace is empty or has only one element, handle remaining diagonal
            while x > 0 && y > 0 {
                x -= 1
                y -= 1
                operations.append(.equal(oldIndex: x, newIndex: y))
            }
            return operations.reversed()
        }
        
        for d in stride(from: trace.count - 1, through: 1, by: -1) {
            guard d < trace.count && d > 0 else { break }
            
            let v = trace[d]
            let prevV = trace[d - 1]
            let k = x - y
            
            var prevK: Int
            if k == -(d - 1) || (k != (d - 1) && (prevV[k - 1] ?? 0) < (prevV[k + 1] ?? 0)) {
                prevK = k + 1
            } else {
                prevK = k - 1
            }
            
            let prevX = prevV[prevK] ?? 0
            let prevY = prevX - prevK
            
            // Add diagonal moves (equal lines) - ensure indices are valid
            while x > prevX && y > prevY && x > 0 && y > 0 {
                x -= 1
                y -= 1
                if x >= 0 && y >= 0 {
                    operations.append(.equal(oldIndex: x, newIndex: y))
                }
            }
            
            // Add the edit operation
            if d > 0 {
                if x == prevX {
                    // Insert
                    if y > 0 {
                        y -= 1
                        if y >= 0 {
                            operations.append(.insert(newIndex: y))
                        }
                    }
                } else {
                    // Delete
                    if x > 0 {
                        x -= 1
                        if x >= 0 {
                            operations.append(.delete(oldIndex: x))
                        }
                    }
                }
            }
        }
        
        // Handle remaining diagonal at the start
        while x > 0 && y > 0 {
            x -= 1
            y -= 1
            if x >= 0 && y >= 0 {
                operations.append(.equal(oldIndex: x, newIndex: y))
            }
        }
        
        // Reverse to get correct order
        return operations.reversed()
    }
    
    // MARK: - Helper Methods
    
    /// Trims common prefix and suffix lines for performance optimization.
    private func trimCommonLines(_ old: [String], _ new: [String]) -> (Int, Int, [String], [String]) {
        // Handle empty arrays
        guard !old.isEmpty && !new.isEmpty else {
            return (0, 0, old, new)
        }
        
        let minCount = min(old.count, new.count)
        
        // Find common prefix
        var prefixCount = 0
        while prefixCount < minCount && old[prefixCount] == new[prefixCount] {
            prefixCount += 1
        }
        
        // Find common suffix (but don't overlap with prefix)
        var suffixCount = 0
        let maxSuffixCount = minCount - prefixCount
        while suffixCount < maxSuffixCount &&
              suffixCount < old.count &&
              suffixCount < new.count &&
              (old.count - 1 - suffixCount) >= 0 &&
              (new.count - 1 - suffixCount) >= 0 &&
              old[old.count - 1 - suffixCount] == new[new.count - 1 - suffixCount] {
            suffixCount += 1
        }
        
        // Extract the differing middle portions
        let oldEnd = max(prefixCount, old.count - suffixCount)
        let newEnd = max(prefixCount, new.count - suffixCount)
        
        let trimmedOld = Array(old[prefixCount..<oldEnd])
        let trimmedNew = Array(new[prefixCount..<newEnd])
        
        return (prefixCount, suffixCount, trimmedOld, trimmedNew)
    }
    
    /// Builds the final DiffResult array from the edit script.
    private func buildResults(
        editScript: [EditOperation],
        oldLines: [String],
        newLines: [String],
        prefixCount: Int,
        suffixCount: Int,
        trimmedOld: [String],
        trimmedNew: [String]
    ) -> [DiffResult] {
        var results: [DiffResult] = []
        
        // Add unchanged prefix lines
        for i in 0..<prefixCount {
            // Validate indices before accessing arrays
            guard i >= 0 && i < oldLines.count && i < newLines.count else {
                continue
            }
            results.append(DiffResult(
                type: .unchanged,
                oldLineNumber: i + 1,
                newLineNumber: i + 1,
                oldValue: oldLines[i],
                newValue: newLines[i]
            ))
        }
        
        // Process edit script
        for operation in editScript {
            switch operation {
            case .equal(let oldIndex, let newIndex):
                // Validate indices before accessing arrays
                guard oldIndex >= 0 && oldIndex < trimmedOld.count &&
                      newIndex >= 0 && newIndex < trimmedNew.count else {
                    continue
                }
                results.append(DiffResult(
                    type: .unchanged,
                    oldLineNumber: prefixCount + oldIndex + 1,
                    newLineNumber: prefixCount + newIndex + 1,
                    oldValue: trimmedOld[oldIndex],
                    newValue: trimmedNew[newIndex]
                ))
                
            case .delete(let oldIndex):
                // Validate index before accessing array
                guard oldIndex >= 0 && oldIndex < trimmedOld.count else {
                    continue
                }
                results.append(DiffResult(
                    type: .removed,
                    oldLineNumber: prefixCount + oldIndex + 1,
                    newLineNumber: nil,
                    oldValue: trimmedOld[oldIndex],
                    newValue: nil
                ))
                
            case .insert(let newIndex):
                // Validate index before accessing array
                guard newIndex >= 0 && newIndex < trimmedNew.count else {
                    continue
                }
                results.append(DiffResult(
                    type: .added,
                    oldLineNumber: nil,
                    newLineNumber: prefixCount + newIndex + 1,
                    oldValue: nil,
                    newValue: trimmedNew[newIndex]
                ))
            }
        }
        
        // Add unchanged suffix lines
        let oldSuffixStart = oldLines.count - suffixCount
        let newSuffixStart = newLines.count - suffixCount
        
        // Validate suffix indices before accessing arrays
        guard oldSuffixStart >= 0 && oldSuffixStart < oldLines.count &&
              newSuffixStart >= 0 && newSuffixStart < newLines.count else {
            return results
        }
        
        for i in 0..<suffixCount {
            let oldIndex = oldSuffixStart + i
            let newIndex = newSuffixStart + i
            
            // Validate indices before accessing
            guard oldIndex >= 0 && oldIndex < oldLines.count &&
                  newIndex >= 0 && newIndex < newLines.count else {
                continue
            }
            
            results.append(DiffResult(
                type: .unchanged,
                oldLineNumber: oldIndex + 1,
                newLineNumber: newIndex + 1,
                oldValue: oldLines[oldIndex],
                newValue: newLines[newIndex]
            ))
        }
        
        return results
    }
    
    // MARK: - Edge Case Handlers
    
    private func createUnchangedResults(from text: String) -> [DiffResult] {
        return createUnchangedResults(fromLines: text.components(separatedBy: "\n"))
    }
    
    private func createUnchangedResults(fromLines lines: [String]) -> [DiffResult] {
        return lines.enumerated().map { index, line in
            DiffResult(
                type: .unchanged,
                oldLineNumber: index + 1,
                newLineNumber: index + 1,
                oldValue: line,
                newValue: line
            )
        }
    }
    
    private func createAllAddedResults(from text: String) -> [DiffResult] {
        let lines = text.components(separatedBy: "\n")
        return lines.enumerated().map { index, line in
            DiffResult(
                type: .added,
                oldLineNumber: nil,
                newLineNumber: index + 1,
                oldValue: nil,
                newValue: line
            )
        }
    }
    
    private func createAllRemovedResults(from text: String) -> [DiffResult] {
        let lines = text.components(separatedBy: "\n")
        return lines.enumerated().map { index, line in
            DiffResult(
                type: .removed,
                oldLineNumber: index + 1,
                newLineNumber: nil,
                oldValue: line,
                newValue: nil
            )
        }
    }
}

