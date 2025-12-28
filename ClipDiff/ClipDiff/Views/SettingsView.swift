//
//  SettingsView.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import SwiftUI

/// Modern, clean settings view
struct SettingsView: View {
    
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var localization = LocalizationManager.shared
    @ObservedObject private var loginItemManager = LoginItemManager.shared
    @AppStorage("isDarkMode") private var isDarkMode: Bool = true
    
    let onBack: () -> Void
    
    // App info
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Minimal Header - only back button
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text(localization.string("back_button"))
                            .font(.system(size: 12))
                    }
                    .foregroundColor(.orange)
                }
                .buttonStyle(.plain)
                
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            
            Divider()
            
            // Content
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Start at Login + Theme (side by side)
                    HStack(spacing: 10) {
                        loginItemToggle
                        themeToggle
                    }
                    
                    // Language Section
                    languageSection
                    
                    // About Section
                    aboutSection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            
            // Footer
            HStack(spacing: 4) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 9))
                Text(localization.string("privacy_footer"))
                    .font(.system(size: 9))
            }
            .foregroundColor(.green)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(headerBackground)
        }
        .frame(width: 380, height: 320)
        .background(backgroundColor)
        .onAppear {
            applyTheme()
        }
    }
    
    // MARK: - Login Item Toggle (Compact)
    
    private var loginItemToggle: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(localization.string("startup_section"), systemImage: "power")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.secondary)
            
            HStack(spacing: 6) {
                    
                Text("")
                Toggle("", isOn: Binding(
                    get: { loginItemManager.isEnabled },
                    set: { newValue in
                        if newValue {
                            loginItemManager.enable()
                        } else {
                            loginItemManager.disable()
                        }
                    }
                ))
                .toggleStyle(SwitchToggleStyle(tint: .orange))
                .labelsHidden()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
        }
    }
    
    // MARK: - Theme Toggle (Compact)
    
    private var themeToggle: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(localization.string("theme_section"), systemImage: "paintbrush.fill")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.secondary)
            
            HStack(spacing: 6) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 14))
                        .foregroundColor(isDarkMode ? .secondary : .orange)
                
                Toggle("", isOn: $isDarkMode)
                    .toggleStyle(SwitchToggleStyle(tint: .orange))
                    .labelsHidden()
                    .onChange(of: isDarkMode) { _, _ in
                        applyTheme()
                    }
                Image(systemName: "moon.fill")
                    .font(.system(size: 14))
                    .foregroundColor(isDarkMode ? .yellow : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
        }
    }
    
    // MARK: - Language Section
    
    private var languageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(localization.string("language_section"), systemImage: "globe")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            
            // 2x2 grid for languages
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    languageButton(.english)
                    languageButton(.turkish)
                }
                HStack(spacing: 6) {
                    languageButton(.german)
                    languageButton(.spanish)
                }
            }
        }
    }
    
    private func languageButton(_ language: LanguageOption) -> some View {
        let isSelected = localization.currentLanguage == language.code
        
        return Button(action: {
            localization.currentLanguage = language.code
        }) {
            HStack(spacing: 6) {
                Text(language.flag)
                    .font(.system(size: 14))
                
                Text(language.displayName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(isSelected ? .orange : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.orange.opacity(0.15) : cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(
                        isSelected ? Color.orange : borderColor,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - About Section
    
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(localization.string("about_section"), systemImage: "info.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            
            HStack(spacing: 10) {
                // App Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(
                            LinearGradient(
                                colors: [.orange, .orange.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 40, height: 40)
                    
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("ClipDiff")
                        .font(.system(size: 13, weight: .bold))
                    
                    Text("v\(appVersion)")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
        }
    }
    
    // MARK: - Theme Application
    
    private func applyTheme() {
        let appearance: NSAppearance? = isDarkMode 
            ? NSAppearance(named: .darkAqua) 
            : NSAppearance(named: .aqua)
        
        // Apply to entire app - this will cascade to windows
        NSApp.appearance = appearance
        
        // Apply only to app windows (not status bar)
        for window in NSApp.windows {
            // Skip status bar related windows
            let className = String(describing: type(of: window))
            if !className.contains("StatusBar") {
                window.appearance = appearance
            }
        }
    }
    
    // MARK: - Styling
    
    private var backgroundColor: Color {
        colorScheme == .dark
            ? Color(nsColor: .windowBackgroundColor)
            : Color(white: 0.98)
    }
    
    private var headerBackground: Color {
        colorScheme == .dark
            ? Color(nsColor: .controlBackgroundColor)
            : Color.white
    }
    
    private var cardBackground: Color {
        colorScheme == .dark
            ? Color(nsColor: .controlBackgroundColor)
            : Color.white
    }
    
    private var borderColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.1)
            : Color.black.opacity(0.08)
    }
}

// MARK: - Language Option

enum LanguageOption: String, CaseIterable {
    case english
    case turkish
    case german
    case spanish
    
    var code: String {
        switch self {
        case .english: return "en"
        case .turkish: return "tr"
        case .german: return "de"
        case .spanish: return "es"
        }
    }
    
    var displayName: String {
        switch self {
        case .english: return "English"
        case .turkish: return "Türkçe"
        case .german: return "Deutsch"
        case .spanish: return "Español"
        }
    }
    
    var flag: String {
        switch self {
        case .english: return "🇺🇸"
        case .turkish: return "🇹🇷"
        case .german: return "🇩🇪"
        case .spanish: return "🇪🇸"
        }
    }
}

// MARK: - Preview

#Preview {
    SettingsView(onBack: {})
}
