//
//  ClipDiffApp.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import SwiftUI

/// ClipDiff - A macOS menu bar application for comparing clipboard contents.
///
/// ## Architecture
/// This app uses NSApplicationDelegateAdaptor to bridge SwiftUI's App lifecycle
/// with AppKit's NSApplicationDelegate. This allows us to:
/// - Create an NSStatusItem for the menu bar icon
/// - Use NSPopover for the main interface
/// - Manage NSWindow for the diff detail view
///
/// ## Menu Bar Only
/// - The app does NOT appear in the Dock (LSUIElement = true in Info.plist)
/// - The app does NOT show in the Cmd+Tab app switcher
/// - All interaction happens via the menu bar icon
///
/// ## Privacy
/// - No network requests are made
/// - Clipboard data is stored only in memory
/// - No data is persisted to disk
/// - No analytics or tracking
@main
struct ClipDiffApp: App {
    
    // MARK: - Properties
    
    /// Bridge to AppKit's NSApplicationDelegate for menu bar functionality
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    // MARK: - Body
    
    var body: some Scene {
        // We use Settings scene as a placeholder since we need at least one scene.
        // The actual UI is managed by AppDelegate via NSStatusItem and NSPopover.
        // This Settings scene is hidden since we don't have any settings UI.
        Settings {
            EmptyView()
        }
    }
}
