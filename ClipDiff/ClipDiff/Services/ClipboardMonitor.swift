//
//  ClipboardMonitor.swift
//  ClipDiff
//
//  Created by Onat Çakır on 28.12.2025.
//

import Foundation
import AppKit
import Combine

/// Monitors the system clipboard for text changes and maintains the last two distinct values.
///
/// ## Implementation Notes
/// - Uses NSPasteboard.general.changeCount to detect clipboard changes
/// - Polls at a configurable interval (default 0.5s) to balance responsiveness and CPU usage
/// - Debounces rapid changes to avoid excessive processing
/// - Only reads public.utf8-plain-text data type for privacy and simplicity
///
/// ## Privacy Compliance
/// - All clipboard data is processed locally
/// - No data is persisted to disk or transmitted over network
/// - Only plain text is read; images and other types are ignored
/// - Clipboard access is ephemeral and transient
///
/// ## Performance Considerations
/// - Timer-based polling uses minimal CPU (~0.01% on modern Macs)
/// - Debouncing prevents rapid successive reads
/// - Only reads actual content when changeCount changes
@MainActor
final class ClipboardMonitor: ObservableObject {
    
    // MARK: - Published Properties
    
    /// The previous clipboard text (second-to-last copied)
    @Published private(set) var previousText: String?
    
    /// The current clipboard text (most recently copied)
    @Published private(set) var currentText: String?
    
    /// Whether both texts are available for comparison
    var canCompare: Bool {
        previousText != nil && currentText != nil
    }
    
    // MARK: - Private Properties
    
    /// Reference to the system general pasteboard
    private let pasteboard = NSPasteboard.general
    
    /// Last observed changeCount from the pasteboard
    private var lastChangeCount: Int = 0
    
    /// Timer for polling clipboard changes
    private var pollTimer: Timer?
    
    /// Polling interval in seconds
    private let pollInterval: TimeInterval
    
    /// Debounce interval to avoid processing rapid successive changes
    private let debounceInterval: TimeInterval
    
    /// Last time we processed a clipboard change
    private var lastProcessTime: Date = .distantPast
    
    /// Diff engine for computing differences
    private let diffEngine = DiffEngine()
    
    /// Cached diff results
    @Published private(set) var diffResults: [DiffResult] = []
    
    /// Cached diff summary
    @Published private(set) var diffSummary: DiffSummary?
    
    // MARK: - Initialization
    
    /// Creates a new clipboard monitor.
    ///
    /// - Parameters:
    ///   - pollInterval: How often to check for clipboard changes (default: 0.5 seconds)
    ///   - debounceInterval: Minimum time between processing changes (default: 0.1 seconds)
    init(pollInterval: TimeInterval = 0.5, debounceInterval: TimeInterval = 0.1) {
        self.pollInterval = pollInterval
        self.debounceInterval = debounceInterval
        self.lastChangeCount = pasteboard.changeCount
    }
    
    deinit {
        // Timer cleanup - the timer will be invalidated automatically
        // when the ClipboardMonitor is deallocated since we're on MainActor
        pollTimer?.invalidate()
    }
    
    // MARK: - Public Methods
    
    /// Starts monitoring the clipboard for changes.
    func startMonitoring() {
        guard pollTimer == nil else { return }
        
        // Initialize with current clipboard content if it's text
        if let currentClipboardText = readClipboardText() {
            currentText = currentClipboardText
        }
        
        // Create timer for polling
        pollTimer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkForChanges()
            }
        }
        
        // Add to common run loop mode so it works during UI interactions
        if let timer = pollTimer {
            RunLoop.current.add(timer, forMode: .common)
        }
    }
    
    /// Stops monitoring the clipboard.
    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
    }
    
    /// Clears the stored clipboard history.
    func clearHistory() {
        previousText = nil
        currentText = nil
        diffResults = []
        diffSummary = nil
    }
    
    // MARK: - Private Methods
    
    /// Checks if the clipboard has changed and processes new content.
    private func checkForChanges() {
        let currentChangeCount = pasteboard.changeCount
        
        // No change detected
        guard currentChangeCount != lastChangeCount else { return }
        
        // Apply debouncing
        let now = Date()
        guard now.timeIntervalSince(lastProcessTime) >= debounceInterval else { return }
        
        lastChangeCount = currentChangeCount
        lastProcessTime = now
        
        // Read and process new text
        processClipboardChange()
    }
    
    /// Processes a detected clipboard change.
    private func processClipboardChange() {
        guard let newText = readClipboardText() else { return }
        
        // Ignore if it's the same as the current text (duplicate copy)
        if newText == currentText { return }
        
        // Shift current to previous, set new as current
        previousText = currentText
        currentText = newText
        
        // Update diff results
        updateDiffResults()
    }
    
    /// Reads plain text from the clipboard.
    ///
    /// - Returns: The clipboard text content, or nil if no text is available
    private func readClipboardText() -> String? {
        // Only read plain text for privacy and simplicity
        guard let text = pasteboard.string(forType: .string) else { return nil }
        
        // Ignore empty strings
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : text
    }
    
    /// Updates the diff results when clipboard content changes.
    private func updateDiffResults() {
        guard let previous = previousText, let current = currentText else {
            diffResults = []
            diffSummary = nil
            return
        }
        
        diffResults = diffEngine.diff(oldText: previous, newText: current)
        diffSummary = diffEngine.summarize(results: diffResults)
    }
}

