//
//  LoginItemManager.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import Foundation
import Combine
import ServiceManagement

/// Manages the app's login item registration using the modern SMAppService API.
///
/// ## Overview
/// This manager provides a clean abstraction for enabling/disabling the app
/// to start automatically when the user logs in to macOS.
///
/// ## Key Features
/// - Uses `SMAppService.loginItem` (available macOS 13+)
/// - Fully App Store–compliant
/// - Sandbox-safe (no entitlements required for login items)
/// - No deprecated APIs (no LaunchAgents, no LSSharedFileList)
///
/// ## Usage
/// ```swift
/// // Check current status
/// if LoginItemManager.shared.isEnabled {
///     print("App will start at login")
/// }
///
/// // Enable auto-start
/// LoginItemManager.shared.enable()
///
/// // Disable auto-start
/// LoginItemManager.shared.disable()
/// ```
///
/// ## First-Launch Flow
/// The manager tracks whether the user has been prompted about auto-start
/// via the `hasPromptedForLoginItem` property. This ensures we only ask once
/// and respect the user's choice.
///
/// ## Distribution Notes
/// This implementation works correctly for both:
/// - DMG-based distribution (non–App Store)
/// - Mac App Store distribution
///
/// No additional code signing entitlements are required for login item functionality.
@MainActor
final class LoginItemManager: ObservableObject {
    
    // MARK: - Singleton
    
    /// Shared instance for app-wide access.
    static let shared = LoginItemManager()
    
    // MARK: - UserDefaults Keys
    
    /// Key for storing whether the user has been prompted for login item setup.
    private static let hasPromptedKey = "hasPromptedForLoginItem"
    
    /// Key for storing the user's login item preference (as a backup/UI sync).
    private static let loginItemEnabledKey = "loginItemEnabled"
    
    // MARK: - Published Properties
    
    /// Whether the login item is currently enabled.
    /// This is the source of truth, read directly from SMAppService.
    @Published private(set) var isEnabled: Bool = false
    
    // MARK: - Computed Properties
    
    /// Whether the user has already been prompted about login item setup.
    /// Once true, we don't automatically show the prompt again.
    var hasPromptedForLoginItem: Bool {
        get { UserDefaults.standard.bool(forKey: Self.hasPromptedKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.hasPromptedKey) }
    }
    
    // MARK: - Initialization
    
    private init() {
        // Sync the current state on initialization
        refreshStatus()
    }
    
    // MARK: - Public Methods
    
    /// Refreshes the current login item status from the system.
    /// Call this if you suspect the status may have changed externally.
    func refreshStatus() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }
    
    /// Enables the app to start at login.
    ///
    /// - Returns: `true` if registration succeeded, `false` otherwise.
    @discardableResult
    func enable() -> Bool {
        do {
            // Register the app as a login item
            try SMAppService.mainApp.register()
            
            // Update state
            isEnabled = true
            UserDefaults.standard.set(true, forKey: Self.loginItemEnabledKey)
            
            return true
        } catch {
            // Log error for debugging (in production, consider proper logging)
            print("LoginItemManager: Failed to enable login item - \(error.localizedDescription)")
            
            // Refresh to get actual status
            refreshStatus()
            return false
        }
    }
    
    /// Disables the app from starting at login.
    ///
    /// - Returns: `true` if unregistration succeeded, `false` otherwise.
    @discardableResult
    func disable() -> Bool {
        do {
            // Unregister the login item
            try SMAppService.mainApp.unregister()
            
            // Update state
            isEnabled = false
            UserDefaults.standard.set(false, forKey: Self.loginItemEnabledKey)
            
            return true
        } catch {
            // Log error for debugging
            print("LoginItemManager: Failed to disable login item - \(error.localizedDescription)")
            
            // Refresh to get actual status
            refreshStatus()
            return false
        }
    }
    
    /// Toggles the login item status.
    ///
    /// - Returns: `true` if the operation succeeded, `false` otherwise.
    @discardableResult
    func toggle() -> Bool {
        if isEnabled {
            return disable()
        } else {
            return enable()
        }
    }
    
    /// Marks that the user has been prompted for login item setup.
    /// Call this after showing the first-launch dialog, regardless of the user's choice.
    func markAsPrompted() {
        hasPromptedForLoginItem = true
    }
    
    // MARK: - Status Description
    
    /// Returns a human-readable description of the current login item status.
    /// Useful for debugging.
    var statusDescription: String {
        switch SMAppService.mainApp.status {
        case .notRegistered:
            return "Not registered (will not start at login)"
        case .enabled:
            return "Enabled (will start at login)"
        case .requiresApproval:
            return "Requires user approval in System Settings"
        case .notFound:
            return "Not found (app may have been moved)"
        @unknown default:
            return "Unknown status"
        }
    }
}

// MARK: - SMAppService.Status Extension

extension SMAppService.Status: @retroactive CustomStringConvertible {
    public var description: String {
        switch self {
        case .notRegistered: return "notRegistered"
        case .enabled: return "enabled"
        case .requiresApproval: return "requiresApproval"
        case .notFound: return "notFound"
        @unknown default: return "unknown"
        }
    }
}

