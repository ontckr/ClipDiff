//
//  PopoverView.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import SwiftUI

/// The main popover view shown when clicking the menu bar icon.
/// Displays side-by-side previews of the last two clipboard texts and a compare button.
struct PopoverView: View {
    
    // MARK: - Properties
    
    @ObservedObject var clipboardMonitor: ClipboardMonitor
    @ObservedObject private var localization = LocalizationManager.shared
    let onCompare: () -> Void
    
    @Environment(\.colorScheme) private var colorScheme
    @State private var showSettings: Bool = false
    
    // MARK: - Body
    
    var body: some View {
        Group {
            if showSettings {
                SettingsView(onBack: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSettings = false
                    }
                })
            } else {
                mainContent
            }
        }
        .frame(width: 380, height: 320)
        .background(backgroundGradient)
        .onDisappear {
            // Reset to main view when popover closes
            showSettings = false
        }
    }
    
    // MARK: - Main Content
    
    private var mainContent: some View {
        VStack(spacing: 16) {
            // Header
            header
            
            // Text previews
            HStack(spacing: 12) {
                textPreview(
                    title: localization.string("previous_text"),
                    text: clipboardMonitor.previousText,
                    isEmpty: clipboardMonitor.previousText == nil,
                    accentColor: .red
                )
                
                textPreview(
                    title: localization.string("current_text"),
                    text: clipboardMonitor.currentText,
                    isEmpty: clipboardMonitor.currentText == nil,
                    accentColor: .green
                )
            }
            
            // Compare button
            bottomSection
        }
        .padding(16)
    }
    
    // MARK: - Subviews
    
    private var header: some View {
        HStack {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(accentGradient)
            
            Text("ClipDiff")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            
            Spacer()
            
            // Clear button
            Button(action: { clipboardMonitor.clearHistory() }) {
                Image(systemName: "trash")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help(localization.string("clear_history"))
            
            // Settings button
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showSettings = true
                }
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help(localization.string("settings_title"))
            .padding(.leading, 8)
        }
    }
    
    private func textPreview(title: String, text: String?, isEmpty: Bool, accentColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(accentColor)
                    .frame(width: 6, height: 6)
                
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
            }
            
            Group {
                if let text = text {
                    ScrollView {
                        Text(text)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(nil)
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "clipboard")
                            .font(.system(size: 24))
                            .foregroundColor(.secondary.opacity(0.5))
                        
                        Text(localization.string("no_text_copied"))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(10)
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        isEmpty ? borderColor : accentColor.opacity(0.3),
                        lineWidth: 1
                    )
            )
        }
    }
    
    private var bottomSection: some View {
        Button(action: onCompare) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 12, weight: .semibold))
                
                Text(localization.string("compare_button"))
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                clipboardMonitor.canCompare
                    ? AnyShapeStyle(accentGradient)
                    : AnyShapeStyle(Color.secondary.opacity(0.3))
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(!clipboardMonitor.canCompare)
    }
    
    // MARK: - Styling
    
    private var backgroundGradient: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color(nsColor: .windowBackgroundColor), Color(nsColor: .windowBackgroundColor).opacity(0.95)]
                : [Color.white, Color.white.opacity(0.98)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    private var accentGradient: LinearGradient {
        LinearGradient(
            colors: [Color.orange, Color.orange.opacity(0.8)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    private var cardBackground: Color {
        colorScheme == .dark
            ? Color(nsColor: .controlBackgroundColor)
            : Color(nsColor: .textBackgroundColor)
    }
    
    private var borderColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.1)
            : Color.black.opacity(0.08)
    }
}

// MARK: - Preview

#Preview {
    PopoverView(
        clipboardMonitor: ClipboardMonitor(),
        onCompare: {}
    )
    .frame(width: 380, height: 320)
}
