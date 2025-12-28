//
//  AppDelegate.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import AppKit
import SwiftUI
import Combine

/// The main application delegate responsible for managing the menu bar status item,
/// popover, and clipboard monitoring.
///
/// ## Architecture Notes
/// - Uses NSStatusItem for menu bar presence
/// - NSPopover backed by SwiftUI view for the main interface
/// - Coordinates between ClipboardMonitor and UI components
/// - Manages the diff detail window lifecycle
/// - Handles first-launch login item prompt
///
/// ## First-Launch Experience
/// On first launch, the app presents a native macOS dialog asking if the user
/// wants ClipDiff to start automatically at login. The user's choice is stored
/// and the dialog is never shown again automatically.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    
    // MARK: - Properties
    
    /// The status item displayed in the menu bar
    private var statusItem: NSStatusItem?
    
    /// The popover shown when clicking the status item
    private var popover: NSPopover?
    
    /// Monitor for detecting clicks outside the popover to dismiss it
    private var eventMonitor: Any?
    
    /// The clipboard monitoring service
    let clipboardMonitor = ClipboardMonitor()
    
    /// The login item manager for auto-start functionality
    let loginItemManager = LoginItemManager.shared
    
    /// Window controller for the diff detail view
    private var diffDetailWindowController: DiffDetailWindowController?
    
    /// Whether differences are currently detected (for icon state)
    @Published var hasDifferences: Bool = false
    
    /// Cancellables for Combine subscriptions
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - NSApplicationDelegate
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupPopover()
        setupEventMonitor()
        
        // Start clipboard monitoring
        clipboardMonitor.startMonitoring()
        
        // Observe clipboard changes to update icon state
        setupClipboardObserver()
        
        // Apply initial theme (default to dark)
        applyTheme()
        
        // Observe theme changes
        observeThemeChanges()
        
        // Show first-launch login item prompt (only once, ever)
        showFirstLaunchLoginItemPromptIfNeeded()
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        clipboardMonitor.stopMonitoring()
        removeEventMonitor()
    }
    
    // MARK: - Setup Methods
    
    /// Creates and configures the menu bar status item.
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            updateStatusItemIcon(hasDifferences: false)
            button.action = #selector(handleStatusItemClick)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            
            // Accessibility
            button.setAccessibilityLabel(NSLocalizedString("menu_bar_accessibility_label", comment: "ClipDiff menu bar button"))
        }
    }
    
    /// Builds the right-click context menu for the status item.
    private func buildStatusItemMenu() -> NSMenu {
        let menu = NSMenu()
        
        // Start at Login toggle
        let loginItem = NSMenuItem(
            title: NSLocalizedString("menu_start_at_login", comment: "Start at Login"),
            action: #selector(toggleLoginItem),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = loginItemManager.isEnabled ? .on : .off
        menu.addItem(loginItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Settings
        let settingsItem = NSMenuItem(
            title: NSLocalizedString("settings_title", comment: "Settings"),
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Quit
        let quitItem = NSMenuItem(
            title: NSLocalizedString("menu_quit", comment: "Quit ClipDiff"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quitItem)
        
        return menu
    }
    
    /// Handles clicks on the status item - left click shows popover, right click shows menu.
    @objc private func handleStatusItemClick() {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }
        
        if event.type == .rightMouseUp {
            // Right click - show context menu
            showStatusItemMenu()
        } else {
            // Left click - show popover
            togglePopover()
        }
    }
    
    /// Shows the status item context menu.
    private func showStatusItemMenu() {
        guard let button = statusItem?.button else { return }
        
        let menu = buildStatusItemMenu()
        statusItem?.menu = menu
        button.performClick(nil)
        statusItem?.menu = nil  // Clear menu so left-click works again
    }
    
    /// Toggles the login item setting.
    @objc private func toggleLoginItem() {
        loginItemManager.toggle()
    }
    
    /// Opens settings (shows popover with settings view).
    @objc private func openSettings() {
        // Show popover first, then navigate to settings
        // This is handled by the PopoverView internally
        togglePopover()
    }
    
    /// Creates and configures the popover with SwiftUI content.
    private func setupPopover() {
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 380, height: 320)
        popover?.behavior = .transient
        popover?.animates = true
        
        // Create SwiftUI hosting controller for the popover content
        let popoverView = PopoverView(
            clipboardMonitor: clipboardMonitor,
            onCompare: { [weak self] in
                self?.showDiffDetailWindow()
            }
        )
        let hostingController = NSHostingController(rootView: popoverView)
        hostingController.view.frame = NSRect(x: 0, y: 0, width: 380, height: 320)
        popover?.contentViewController = hostingController
    }
    
    /// Sets up an event monitor to close the popover when clicking outside.
    private func setupEventMonitor() {
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            if let popover = self?.popover, popover.isShown {
                popover.performClose(nil)
            }
        }
    }
    
    /// Removes the event monitor.
    private func removeEventMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
    
    /// Sets up observation of clipboard changes to update the icon.
    private func setupClipboardObserver() {
        // Use Combine to observe diff summary changes
        Task { @MainActor in
            for await summary in clipboardMonitor.$diffSummary.values {
                let differences = summary?.hasDifferences ?? false
                self.hasDifferences = differences
                // Icon stays the same, no update needed
            }
        }
    }
    
    // MARK: - UI Updates
    
    /// Sets up the status item icon - always the same outline icon
    private func updateStatusItemIcon(hasDifferences: Bool) {
        guard let button = statusItem?.button else { return }
        
        // Always use the same outline icon - doc.on.doc
        // isTemplate = true makes it adapt to light/dark menu bar automatically
        if let image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: "ClipDiff") {
            image.isTemplate = true
            button.image = image
        }
        
        // No color tint - let the system handle light/dark appearance
        button.contentTintColor = nil
    }
    
    // MARK: - Actions
    
    /// Toggles the popover visibility.
    private func togglePopover() {
        guard let popover = popover, let button = statusItem?.button else { return }
        
        if popover.isShown {
            popover.performClose(nil)
        } else {
            // Apply theme to popover before showing
            applyThemeToPopover()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
    
    /// Shows the diff detail window with full comparison view.
    func showDiffDetailWindow() {
        // Close the popover first
        popover?.performClose(nil)
        
        // Create or show the diff detail window
        if diffDetailWindowController == nil {
            diffDetailWindowController = DiffDetailWindowController(clipboardMonitor: clipboardMonitor)
        }
        
        diffDetailWindowController?.showWindow(nil)
        diffDetailWindowController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    /// Closes the diff detail window.
    func closeDiffDetailWindow() {
        diffDetailWindowController?.close()
        diffDetailWindowController = nil
    }
    
    // MARK: - Theme Management
    
    /// Gets the current theme setting (default to dark)
    private var isDarkMode: Bool {
        // Default to true (dark mode) if not set
        if UserDefaults.standard.object(forKey: "isDarkMode") == nil {
            UserDefaults.standard.set(true, forKey: "isDarkMode")
            return true
        }
        return UserDefaults.standard.bool(forKey: "isDarkMode")
    }
    
    /// Applies the current theme to the entire app
    private func applyTheme() {
        let appearance: NSAppearance? = isDarkMode 
            ? NSAppearance(named: .darkAqua) 
            : NSAppearance(named: .aqua)
        
        NSApp.appearance = appearance
        
        // Apply to all windows including popovers, but NOT the status item
        for window in NSApp.windows {
            window.appearance = appearance
        }
        
        // Apply to popover
        applyThemeToPopover()
        
        // Ensure status item icon stays unaffected by app theme
        // It should follow the system menu bar appearance (not app theme)
        if let button = statusItem?.button {
            button.appearance = nil  // Use system default for menu bar
        }
    }
    
    /// Applies theme specifically to the popover
    private func applyThemeToPopover() {
        let appearance: NSAppearance? = isDarkMode 
            ? NSAppearance(named: .darkAqua) 
            : NSAppearance(named: .aqua)
        
        popover?.appearance = appearance
        popover?.contentViewController?.view.window?.appearance = appearance
    }
    
    /// Observes changes to theme settings
    private func observeThemeChanges() {
        UserDefaults.standard.publisher(for: \.isDarkModeKey)
            .sink { [weak self] _ in
                self?.applyTheme()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - First-Launch Login Item Prompt
    
    /// Shows a native macOS dialog asking if the user wants ClipDiff to start at login.
    /// This is shown only ONCE, on first launch. The choice is stored via LoginItemManager.
    private func showFirstLaunchLoginItemPromptIfNeeded() {
        // Only show if we haven't prompted before
        guard !loginItemManager.hasPromptedForLoginItem else { return }
        
        // Mark as prompted immediately to prevent duplicate dialogs
        loginItemManager.markAsPrompted()
        
        // Create a native NSAlert (respects system appearance, feels native)
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("login_item_prompt_title", comment: "Start at Login?")
        alert.informativeText = NSLocalizedString("login_item_prompt_message", comment: "Would you like ClipDiff to start automatically when you log in to your Mac? You can change this later in Settings.")
        
        // Add buttons - primary action first (rightmost button)
        alert.addButton(withTitle: NSLocalizedString("login_item_prompt_yes", comment: "Yes"))
        alert.addButton(withTitle: NSLocalizedString("login_item_prompt_no", comment: "No Thanks"))
        
        // Style the alert
        alert.alertStyle = .informational
        
        // Add app icon to the alert
        if let appIcon = NSImage(named: NSImage.applicationIconName) {
            alert.icon = appIcon
        }
        
        // Show the alert
        // Note: We run this after a short delay to ensure the app has fully launched
        // and the menu bar item is visible
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            let response = alert.runModal()
            
            if response == .alertFirstButtonReturn {
                // User clicked "Yes" - enable login item
                self?.loginItemManager.enable()
            }
            // If user clicked "No Thanks", we do nothing - login item stays disabled
        }
    }
}

// MARK: - UserDefaults Extension

extension UserDefaults {
    @objc dynamic var isDarkModeKey: Bool {
        return bool(forKey: "isDarkMode")
    }
}
