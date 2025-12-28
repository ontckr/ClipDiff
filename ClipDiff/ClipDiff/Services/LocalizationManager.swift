//
//  LocalizationManager.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import Foundation
import SwiftUI
import Combine

/// Manages app localization with runtime language switching support
@MainActor
final class LocalizationManager: ObservableObject {
    
    static let shared = LocalizationManager()
    
    @Published var currentLanguage: String {
        didSet {
            UserDefaults.standard.set(currentLanguage, forKey: "appLanguage")
            updateBundle()
        }
    }
    
    private var bundle: Bundle = .main
    
    private init() {
        // Load saved language or default to English
        if let savedLanguage = UserDefaults.standard.string(forKey: "appLanguage") {
            self.currentLanguage = savedLanguage
        } else {
            self.currentLanguage = "en"
        }
        updateBundle()
    }
    
    private func updateBundle() {
        if let path = Bundle.main.path(forResource: currentLanguage, ofType: "lproj"),
           let langBundle = Bundle(path: path) {
            bundle = langBundle
        } else {
            bundle = .main
        }
        
        // Force UI refresh
        objectWillChange.send()
    }
    
    /// Get localized string for key
    func string(_ key: String) -> String {
        if currentLanguage == "system" {
            return NSLocalizedString(key, comment: "")
        }
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}

// MARK: - View Extension for Localization

extension View {
    /// Force view to update when language changes
    func localized() -> some View {
        self.environmentObject(LocalizationManager.shared)
    }
}

