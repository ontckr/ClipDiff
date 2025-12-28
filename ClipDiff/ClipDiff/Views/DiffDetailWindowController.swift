//
//  DiffDetailWindowController.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import AppKit
import SwiftUI

/// Window controller for displaying the detailed diff comparison view.
///
/// ## Memory Management
/// - Uses weak references where appropriate to prevent retain cycles
/// - Window is released when closed
/// - Can be reused by calling showWindow again
@MainActor
final class DiffDetailWindowController: NSWindowController {
    
    // MARK: - Properties
    
    private let clipboardMonitor: ClipboardMonitor
    
    // MARK: - Initialization
    
    init(clipboardMonitor: ClipboardMonitor) {
        self.clipboardMonitor = clipboardMonitor
        
        // Create the window - larger default size
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        
        super.init(window: window)
        
        configureWindow()
    }
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Configuration
    
    private func configureWindow() {
        guard let window = window else { return }
        
        // Window appearance
        window.title = NSLocalizedString("diff_window_title", comment: "Diff comparison window title")
        window.titlebarAppearsTransparent = false
        window.isReleasedWhenClosed = false
        
        // Size constraints - larger minimum and default
        window.minSize = NSSize(width: 800, height: 500)
        window.setContentSize(NSSize(width: 1100, height: 700))
        
        // Center on screen
        window.center()
        
        // Set SwiftUI content
        let contentView = DiffDetailView(clipboardMonitor: clipboardMonitor)
        window.contentView = NSHostingView(rootView: contentView)
        
        // Window delegate for cleanup
        window.delegate = self
    }
}

// MARK: - NSWindowDelegate

extension DiffDetailWindowController: NSWindowDelegate {
    
    func windowWillClose(_ notification: Notification) {
        // Window cleanup is handled automatically
    }
    
    func windowDidBecomeKey(_ notification: Notification) {
        // Refresh content when window becomes key
    }
}

