//
//  WordDiffEngine.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import Foundation

/// Represents a word-level change within a line
struct WordChange: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let type: WordChangeType
}

enum WordChangeType: Equatable {
    case unchanged
    case added
    case removed
}

/// Result of comparing two lines at word level
struct LineDiff: Identifiable, Equatable {
    let id = UUID()
    let lineNumber: Int
    let oldWords: [WordChange]
    let newWords: [WordChange]
    let changeType: LineChangeType
}

enum LineChangeType: Equatable {
    case unchanged
    case modified  // Line exists in both but has word-level changes
    case added     // Line only in new text
    case removed   // Line only in old text
}

/// Engine for computing word-level diffs within lines
final class WordDiffEngine {
    
    /// Computes a side-by-side diff with word-level granularity
    func computeSideBySideDiff(oldText: String, newText: String) -> [LineDiff] {
        // Normalize texts - trim leading/trailing whitespace to avoid line count issues
        let normalizedOld = oldText.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedNew = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // If texts are identical, return unchanged
        if normalizedOld == normalizedNew {
            let lines = normalizedOld.components(separatedBy: "\n")
            return lines.enumerated().map { index, line in
                LineDiff(
                    lineNumber: index + 1,
                    oldWords: [WordChange(text: line, type: .unchanged)],
                    newWords: [WordChange(text: line, type: .unchanged)],
                    changeType: .unchanged
                )
            }
        }
        
        // Handle empty cases
        if normalizedOld.isEmpty && normalizedNew.isEmpty {
            return []
        }
        
        if normalizedOld.isEmpty {
            // Everything is added
            let lines = normalizedNew.components(separatedBy: "\n")
            return lines.enumerated().map { index, line in
                LineDiff(
                    lineNumber: index + 1,
                    oldWords: [],
                    newWords: [WordChange(text: line, type: .added)],
                    changeType: .added
                )
            }
        }
        
        if normalizedNew.isEmpty {
            // Everything is removed
            let lines = normalizedOld.components(separatedBy: "\n")
            return lines.enumerated().map { index, line in
                LineDiff(
                    lineNumber: index + 1,
                    oldWords: [WordChange(text: line, type: .removed)],
                    newWords: [],
                    changeType: .removed
                )
            }
        }
        
        let oldLines = normalizedOld.components(separatedBy: "\n")
        let newLines = normalizedNew.components(separatedBy: "\n")
        
        // For texts with same line count, compare line by line with word-level diff
        // This handles the common case of small edits within paragraphs
        if oldLines.count == newLines.count {
            return zip(oldLines, newLines).enumerated().map { index, pair in
                computeSingleLineDiff(oldLine: pair.0, newLine: pair.1, lineNumber: index + 1)
            }
        }
        
        // For different line counts, use smart line alignment
        return computeMultiLineDiff(oldLines: oldLines, newLines: newLines)
    }
    
    // MARK: - Single Line Comparison
    
    /// Computes word-level diff for a single line pair
    private func computeSingleLineDiff(oldLine: String, newLine: String, lineNumber: Int) -> LineDiff {
        if oldLine == newLine {
            return LineDiff(
                lineNumber: lineNumber,
                oldWords: [WordChange(text: oldLine, type: .unchanged)],
                newWords: [WordChange(text: newLine, type: .unchanged)],
                changeType: .unchanged
            )
        }
        
        // Do word-level diff
        let (oldWords, newWords) = computeWordDiff(oldLine: oldLine, newLine: newLine)
        
        // Check if there are actual changes
        let hasChanges = oldWords.contains { $0.type != .unchanged } || 
                         newWords.contains { $0.type != .unchanged }
        
        return LineDiff(
            lineNumber: lineNumber,
            oldWords: oldWords,
            newWords: newWords,
            changeType: hasChanges ? .modified : .unchanged
        )
    }
    
    // MARK: - Multi-Line Comparison
    
    /// Computes diff for multiple lines using LCS-based alignment
    private func computeMultiLineDiff(oldLines: [String], newLines: [String]) -> [LineDiff] {
        var results: [LineDiff] = []
        var lineNumber = 1
        
        // Use LCS to find matching line indices
        let lcs = computeLineLCS(oldLines, newLines)
        
        var oldIndex = 0
        var newIndex = 0
        var lcsIndex = 0
        
        while oldIndex < oldLines.count || newIndex < newLines.count {
            if lcsIndex < lcs.count {
                let (lcsOldIdx, lcsNewIdx) = lcs[lcsIndex]
                
                // Handle lines before the LCS match
                while oldIndex < lcsOldIdx && newIndex < lcsNewIdx {
                    // Both have lines before match - check if they're similar
                    let similarity = computeSimilarity(oldLines[oldIndex], newLines[newIndex])
                    if similarity > 0.5 {
                        // Similar enough - treat as modified
                        let diff = computeSingleLineDiff(
                            oldLine: oldLines[oldIndex],
                            newLine: newLines[newIndex],
                            lineNumber: lineNumber
                        )
                        results.append(diff)
                        oldIndex += 1
                        newIndex += 1
                    } else {
                        // Not similar - removed from old
                        results.append(LineDiff(
                            lineNumber: lineNumber,
                            oldWords: [WordChange(text: oldLines[oldIndex], type: .removed)],
                            newWords: [],
                            changeType: .removed
                        ))
                        oldIndex += 1
                    }
                    lineNumber += 1
                }
                
                // Remaining removed lines
                while oldIndex < lcsOldIdx {
                    results.append(LineDiff(
                        lineNumber: lineNumber,
                        oldWords: [WordChange(text: oldLines[oldIndex], type: .removed)],
                        newWords: [],
                        changeType: .removed
                    ))
                    oldIndex += 1
                    lineNumber += 1
                }
                
                // Remaining added lines
                while newIndex < lcsNewIdx {
                    results.append(LineDiff(
                        lineNumber: lineNumber,
                        oldWords: [],
                        newWords: [WordChange(text: newLines[newIndex], type: .added)],
                        changeType: .added
                    ))
                    newIndex += 1
                    lineNumber += 1
                }
                
                // The LCS match - lines might be identical or similar
                if oldIndex < oldLines.count && newIndex < newLines.count {
                    let diff = computeSingleLineDiff(
                        oldLine: oldLines[oldIndex],
                        newLine: newLines[newIndex],
                        lineNumber: lineNumber
                    )
                    results.append(diff)
                    oldIndex += 1
                    newIndex += 1
                    lineNumber += 1
                }
                lcsIndex += 1
            } else {
                // No more LCS matches
                while oldIndex < oldLines.count && newIndex < newLines.count {
                    // Check similarity
                    let similarity = computeSimilarity(oldLines[oldIndex], newLines[newIndex])
                    if similarity > 0.5 {
                        let diff = computeSingleLineDiff(
                            oldLine: oldLines[oldIndex],
                            newLine: newLines[newIndex],
                            lineNumber: lineNumber
                        )
                        results.append(diff)
                        oldIndex += 1
                        newIndex += 1
                    } else {
                        results.append(LineDiff(
                            lineNumber: lineNumber,
                            oldWords: [WordChange(text: oldLines[oldIndex], type: .removed)],
                            newWords: [],
                            changeType: .removed
                        ))
                        oldIndex += 1
                    }
                    lineNumber += 1
                }
                
                while oldIndex < oldLines.count {
                    results.append(LineDiff(
                        lineNumber: lineNumber,
                        oldWords: [WordChange(text: oldLines[oldIndex], type: .removed)],
                        newWords: [],
                        changeType: .removed
                    ))
                    oldIndex += 1
                    lineNumber += 1
                }
                
                while newIndex < newLines.count {
                    results.append(LineDiff(
                        lineNumber: lineNumber,
                        oldWords: [],
                        newWords: [WordChange(text: newLines[newIndex], type: .added)],
                        changeType: .added
                    ))
                    newIndex += 1
                    lineNumber += 1
                }
            }
        }
        
        return results
    }
    
    // MARK: - Similarity Calculation
    
    /// Computes similarity ratio between two strings (0.0 to 1.0)
    private func computeSimilarity(_ s1: String, _ s2: String) -> Double {
        if s1 == s2 { return 1.0 }
        if s1.isEmpty || s2.isEmpty { return 0.0 }
        
        let words1 = Set(s1.components(separatedBy: .whitespaces).filter { !$0.isEmpty })
        let words2 = Set(s2.components(separatedBy: .whitespaces).filter { !$0.isEmpty })
        
        if words1.isEmpty && words2.isEmpty { return 1.0 }
        if words1.isEmpty || words2.isEmpty { return 0.0 }
        
        let intersection = words1.intersection(words2).count
        let union = words1.union(words2).count
        
        return Double(intersection) / Double(union)
    }
    
    // MARK: - Line LCS
    
    /// Computes LCS indices for line matching (exact matches only)
    private func computeLineLCS(_ old: [String], _ new: [String]) -> [(Int, Int)] {
        let m = old.count
        let n = new.count
        
        guard m > 0 && n > 0 else { return [] }
        
        // DP table
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        
        for i in 1...m {
            for j in 1...n {
                if old[i - 1] == new[j - 1] {
                    dp[i][j] = dp[i - 1][j - 1] + 1
                } else {
                    dp[i][j] = max(dp[i - 1][j], dp[i][j - 1])
                }
            }
        }
        
        // Backtrack to find LCS indices
        var result: [(Int, Int)] = []
        var i = m
        var j = n
        
        while i > 0 && j > 0 {
            if old[i - 1] == new[j - 1] {
                result.append((i - 1, j - 1))
                i -= 1
                j -= 1
            } else if dp[i - 1][j] > dp[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        
        return result.reversed()
    }
    
    // MARK: - Word-Level Diff
    
    /// Computes word-level diff between two lines
    /// Returns separate arrays for old and new sides, preserving word positions
    private func computeWordDiff(oldLine: String, newLine: String) -> ([WordChange], [WordChange]) {
        let oldTokens = tokenize(oldLine)
        let newTokens = tokenize(newLine)
        
        // Handle empty cases
        if oldTokens.isEmpty && newTokens.isEmpty {
            return ([], [])
        }
        
        if oldTokens.isEmpty {
            return ([], newTokens.map { WordChange(text: $0, type: .added) })
        }
        
        if newTokens.isEmpty {
            return (oldTokens.map { WordChange(text: $0, type: .removed) }, [])
        }
        
        // Find LCS of tokens
        let lcs = computeTokenLCS(oldTokens, newTokens)
        
        var oldResult: [WordChange] = []
        var newResult: [WordChange] = []
        
        var oldIdx = 0
        var newIdx = 0
        var lcsIdx = 0
        
        while oldIdx < oldTokens.count || newIdx < newTokens.count {
            if lcsIdx < lcs.count {
                let (lcsOldIdx, lcsNewIdx) = lcs[lcsIdx]
                
                // Tokens removed from old (before LCS match)
                while oldIdx < lcsOldIdx {
                    oldResult.append(WordChange(text: oldTokens[oldIdx], type: .removed))
                    oldIdx += 1
                }
                
                // Tokens added to new (before LCS match)
                while newIdx < lcsNewIdx {
                    newResult.append(WordChange(text: newTokens[newIdx], type: .added))
                    newIdx += 1
                }
                
                // Matching token (unchanged)
                if oldIdx < oldTokens.count && newIdx < newTokens.count {
                    oldResult.append(WordChange(text: oldTokens[oldIdx], type: .unchanged))
                    newResult.append(WordChange(text: newTokens[newIdx], type: .unchanged))
                    oldIdx += 1
                    newIdx += 1
                }
                lcsIdx += 1
            } else {
                // Remaining tokens after all LCS matches
                while oldIdx < oldTokens.count {
                    oldResult.append(WordChange(text: oldTokens[oldIdx], type: .removed))
                    oldIdx += 1
                }
                while newIdx < newTokens.count {
                    newResult.append(WordChange(text: newTokens[newIdx], type: .added))
                    newIdx += 1
                }
            }
        }
        
        return (oldResult, newResult)
    }
    
    /// Tokenizes a line into words while preserving punctuation attached to words
    /// Example: "Hello, world!" -> ["Hello,", " ", "world!"]
    private func tokenize(_ line: String) -> [String] {
        var tokens: [String] = []
        var currentToken = ""
        var inWord = false
        
        for char in line {
            if char.isWhitespace {
                if inWord {
                    // End current word
                    if !currentToken.isEmpty {
                        tokens.append(currentToken)
                    }
                    currentToken = String(char)
                    inWord = false
                } else {
                    // Continue whitespace
                    currentToken.append(char)
                }
            } else {
                if !inWord {
                    // Start new word - save whitespace first if any
                    if !currentToken.isEmpty {
                        tokens.append(currentToken)
                    }
                    currentToken = String(char)
                    inWord = true
                } else {
                    // Continue word
                    currentToken.append(char)
                }
            }
        }
        
        // Don't forget the last token
        if !currentToken.isEmpty {
            tokens.append(currentToken)
        }
        
        return tokens
    }
    
    /// Computes LCS for tokens
    private func computeTokenLCS(_ old: [String], _ new: [String]) -> [(Int, Int)] {
        let m = old.count
        let n = new.count
        
        guard m > 0 && n > 0 else { return [] }
        
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        
        for i in 1...m {
            for j in 1...n {
                if old[i - 1] == new[j - 1] {
                    dp[i][j] = dp[i - 1][j - 1] + 1
                } else {
                    dp[i][j] = max(dp[i - 1][j], dp[i][j - 1])
                }
            }
        }
        
        var result: [(Int, Int)] = []
        var i = m
        var j = n
        
        while i > 0 && j > 0 {
            if old[i - 1] == new[j - 1] {
                result.append((i - 1, j - 1))
                i -= 1
                j -= 1
            } else if dp[i - 1][j] > dp[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        
        return result.reversed()
    }
}
