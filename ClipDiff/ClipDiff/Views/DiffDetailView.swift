//
//  DiffDetailView.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import SwiftUI

/// A side-by-side diff view with word-level highlighting
/// Left: Old text with removed parts in red
/// Right: New text with added parts in green
struct DiffDetailView: View {
    
    // MARK: - Properties
    
    @ObservedObject var clipboardMonitor: ClipboardMonitor
    @ObservedObject private var localization = LocalizationManager.shared
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var lineDiffs: [LineDiff] = []
    
    private let wordDiffEngine = WordDiffEngine()
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: 0) {
            // Toolbar with legend
            toolbar
            
            Divider()
            
            // Content
            if clipboardMonitor.previousText == nil || clipboardMonitor.currentText == nil {
                emptyState
            } else {
                sideBySideView
            }
        }
        .frame(minWidth: 800, minHeight: 500)
        .background(backgroundColor)
        .onAppear {
            updateDiffs()
        }
        .onChange(of: clipboardMonitor.previousText) { _, _ in
            updateDiffs()
        }
        .onChange(of: clipboardMonitor.currentText) { _, _ in
            updateDiffs()
        }
    }
    
    // MARK: - Toolbar
    
    private var toolbar: some View {
        HStack(spacing: 16) {
            Text("ClipDiff")
                .font(.system(size: 14, weight: .bold))
            
            Spacer()
            
            // Legend
            HStack(spacing: 20) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.red.opacity(0.3))
                        .frame(width: 20, height: 14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(Color.red.opacity(0.5), lineWidth: 1)
                        )
                    Text(localization.string("removed_short"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.green.opacity(0.3))
                        .frame(width: 20, height: 14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(Color.green.opacity(0.5), lineWidth: 1)
                        )
                    Text(localization.string("added_short"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(toolbarBackground)
    }
    
    // MARK: - Side by Side View
    
    private var sideBySideView: some View {
        HStack(spacing: 0) {
            // Left panel - Previous text
            VStack(spacing: 0) {
                panelHeader(
                    title: localization.string("previous_text"),
                    color: .red
                )
                
                Divider()
                
                GeometryReader { geometry in
                    ScrollView(.vertical) {
                        DiffTextView(
                            lineDiffs: lineDiffs,
                            showOldText: true,
                            colorScheme: colorScheme,
                            availableWidth: geometry.size.width - 32
                        )
                        .padding(16)
                    }
                }
                .background(panelBackground)
            }
            
            // Divider
            Rectangle()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 1)
            
            // Right panel - Current text
            VStack(spacing: 0) {
                panelHeader(
                    title: localization.string("current_text"),
                    color: .green
                )
                
                Divider()
                
                GeometryReader { geometry in
                    ScrollView(.vertical) {
                        DiffTextView(
                            lineDiffs: lineDiffs,
                            showOldText: false,
                            colorScheme: colorScheme,
                            availableWidth: geometry.size.width - 32
                        )
                        .padding(16)
                    }
                }
                .background(panelBackground)
            }
        }
    }
    
    private func panelHeader(title: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
    }
    
    // MARK: - Empty State
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.5))
            
            Text(localization.string("no_diff_available"))
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.secondary)
            
            Text(localization.string("copy_two_texts_hint"))
                .font(.system(size: 13))
                .foregroundColor(.secondary.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Helper Methods
    
    private func updateDiffs() {
        guard let oldText = clipboardMonitor.previousText,
              let newText = clipboardMonitor.currentText else {
            lineDiffs = []
            return
        }
        
        lineDiffs = wordDiffEngine.computeSideBySideDiff(oldText: oldText, newText: newText)
    }
    
    // MARK: - Styling
    
    private var backgroundColor: Color {
        colorScheme == .dark
            ? Color(nsColor: .windowBackgroundColor)
            : Color(nsColor: .textBackgroundColor)
    }
    
    private var toolbarBackground: Color {
        colorScheme == .dark
            ? Color(nsColor: .controlBackgroundColor)
            : Color(nsColor: .windowBackgroundColor)
    }
    
    private var panelBackground: Color {
        colorScheme == .dark
            ? Color(nsColor: .textBackgroundColor).opacity(0.5)
            : Color.white
    }
}

// MARK: - Diff Text View with Word Wrapping

struct DiffTextView: View {
    let lineDiffs: [LineDiff]
    let showOldText: Bool
    let colorScheme: ColorScheme
    let availableWidth: CGFloat
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(lineDiffs.enumerated()), id: \.offset) { index, diff in
                lineView(diff: diff, lineNumber: index + 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    
    @ViewBuilder
    private func lineView(diff: LineDiff, lineNumber: Int) -> some View {
        HStack(alignment: .top, spacing: 8) {
            // Line number
            Text("\(lineNumber)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary.opacity(0.5))
                .frame(width: 25, alignment: .trailing)
            
            // Content with word wrapping using AttributedString
            if showOldText {
                oldTextContent(diff: diff)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                newTextContent(diff: diff)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    
    @ViewBuilder
    private func oldTextContent(diff: LineDiff) -> some View {
        switch diff.changeType {
        case .unchanged:
            Text(diff.oldWords.map { $0.text }.joined())
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.primary)
            
        case .modified:
            Text(buildAttributedString(words: diff.oldWords, isOldSide: true))
                .font(.system(size: 13, design: .monospaced))
            
        case .removed:
            Text(diff.oldWords.map { $0.text }.joined())
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.primary)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.red.opacity(colorScheme == .dark ? 0.35 : 0.2))
                .cornerRadius(3)
            
        case .added:
            // Empty placeholder
            Text(" ")
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.clear)
        }
    }
    
    @ViewBuilder
    private func newTextContent(diff: LineDiff) -> some View {
        switch diff.changeType {
        case .unchanged:
            Text(diff.newWords.map { $0.text }.joined())
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.primary)
            
        case .modified:
            Text(buildAttributedString(words: diff.newWords, isOldSide: false))
                .font(.system(size: 13, design: .monospaced))
            
        case .added:
            Text(diff.newWords.map { $0.text }.joined())
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.primary)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.green.opacity(colorScheme == .dark ? 0.35 : 0.2))
                .cornerRadius(3)
            
        case .removed:
            // Empty placeholder
            Text(" ")
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.clear)
        }
    }
    
    private func buildAttributedString(words: [WordChange], isOldSide: Bool) -> AttributedString {
        var result = AttributedString()
        
        for word in words {
            var attributedWord = AttributedString(word.text)
            
            let shouldHighlight: Bool
            if isOldSide {
                shouldHighlight = word.type == .removed
            } else {
                shouldHighlight = word.type == .added
            }
            
            if shouldHighlight {
                let highlightColor: Color = isOldSide
                    ? Color.red.opacity(colorScheme == .dark ? 0.4 : 0.25)
                    : Color.green.opacity(colorScheme == .dark ? 0.4 : 0.25)
                
                attributedWord.backgroundColor = highlightColor
                attributedWord.foregroundColor = colorScheme == .dark ? .white : .black
            } else if word.type == .unchanged {
                // Normal text
                attributedWord.foregroundColor = colorScheme == .dark ? Color.white : Color.black
            } else {
                // Skip words that don't belong to this side (added words in old side, removed in new)
                continue
            }
            
            result.append(attributedWord)
        }
        
        return result
    }
}

// MARK: - Preview

#Preview {
    DiffDetailView(clipboardMonitor: ClipboardMonitor())
        .frame(width: 1100, height: 700)
}
