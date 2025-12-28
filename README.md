# ClipDiff

<p align="center">
  <img src="https://img.shields.io/badge/Platform-macOS-blue.svg" alt="Platform: macOS">
  <img src="https://img.shields.io/badge/Swift-5.9+-orange.svg" alt="Swift 5.9+">
  <img src="https://img.shields.io/badge/SwiftUI-5.0+-purple.svg" alt="SwiftUI 5.0+">
  <img src="https://img.shields.io/badge/License-MIT-green.svg" alt="License: MIT">
</p>

**ClipDiff** is a lightweight macOS menu bar application that compares your last two clipboard entries with **word-level highlighting**. Perfect for developers, writers, translators, and anyone who frequently compares text snippets.

---

## 📋 Table of Contents

- [Features](#-features)
- [Architecture](#-architecture)
- [Project Structure](#-project-structure)
- [Core Components](#-core-components)
- [Diff Algorithm](#-diff-algorithm)
- [Localization](#-localization)
- [Privacy & Security](#-privacy--security)
- [Installation](#-installation)
- [Usage](#-usage)
- [Testing](#-testing)
- [Requirements](#-requirements)
- [License](#-license)

---

## ✨ Features

| Feature | Description |
|---------|-------------|
| 🖥️ **Menu Bar Only** | Lives in your menu bar, never clutters your Dock |
| 📋 **Auto Clipboard Monitoring** | Automatically tracks your last two copied texts |
| 🔍 **Word-Level Diff** | Precise word-by-word comparison highlighting |
| 🎨 **Side-by-Side View** | Git-style comparison with green (added) / red (removed) |
| 🌍 **4 Languages** | English, Turkish, German, Spanish - switch instantly |
| 🌙 **Theme Switch** | Dark / Light mode toggle |
| 🚀 **Start at Login** | Optional auto-start when you log in to macOS |
| 🔒 **Privacy Focused** | No network, no persistence, no tracking |
| ⚡ **Lightweight** | Minimal CPU usage (~0.01%) |
| 📱 **Modern UI** | Clean, minimal SwiftUI interface |

---

## 📸 Screenshots

### Menu Bar Popover
```
┌─────────────────────────────────────────┐
│  📄 ClipDiff                     🗑️ ⚙️  │
├──────────────────┬──────────────────────┤
│ 🔴 PREVIOUS      │ 🟢 CURRENT           │
│  ┌────────────┐  │  ┌────────────────┐  │
│  │ Old text   │  │  │ New text here  │  │
│  │ content    │  │  │ with changes   │  │
│  └────────────┘  │  └────────────────┘  │
├──────────────────┴──────────────────────┤
│  ┌──────────────────────────────────┐   │
│  │         ↔️  Compare               │  │
│  └──────────────────────────────────┘   │
└─────────────────────────────────────────┘
```

---

## 🏗️ Architecture

ClipDiff follows a clean, modular architecture optimized for macOS menu bar applications.

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        ClipDiffApp                              │
│                    (SwiftUI App Entry)                          │
│                            │                                    │
│                            ▼                                    │
│              ┌─────────────────────────┐                        │
│              │    NSApplicationDelegate │                        │
│              │      Adaptor Bridge      │                        │
│              └───────────┬─────────────┘                        │
│                          │                                      │
│                          ▼                                      │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │                    AppDelegate                            │  │
│  │  ┌─────────────┐  ┌──────────────┐  ┌─────────────────┐   │  │
│  │  │ NSStatusItem│  │  NSPopover   │  │ Window Manager  │   │  │
│  │  │ (Menu Bar)  │  │  (Popover)   │  │ (Detail View)   │   │  │
│  │  └─────────────┘  └──────────────┘  └─────────────────┘   │  │
│  │         │                │                   │            │  │
│  │         └────────────────┼───────────────────┘            │  │
│  │                          │                                │  │
│  │  ┌───────────────────────┼───────────────────────────┐    │  │
│  │  │                       ▼                           │    │  │
│  │  │  ┌─────────────────────────┐  ┌────────────────┐  │    │  │
│  │  │  │  ClipboardMonitor      │  │LocalizationMgr │  │    │  │
│  │  │  │  (Observable)          │  │  (Singleton)   │  │    │  │
│  │  │  └───────────┬────────────┘  └────────────────┘  │    │  │
│  │  │              │                                    │    │  │
│  │  │              ▼                                    │    │  │
│  │  │  ┌─────────────────────────┐                      │    │  │
│  │  │  │    WordDiffEngine       │                      │    │  │
│  │  │  │  (LCS + Word Diff)      │                      │    │  │
│  │  │  └─────────────────────────┘                      │    │  │
│  │  └───────────────────────────────────────────────────┘    │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

### Design Patterns Used

| Pattern | Usage |
|---------|-------|
| **Delegation** | `NSApplicationDelegateAdaptor` bridges SwiftUI ↔ AppKit |
| **Observer** | `@Published` properties with Combine for reactive updates |
| **Singleton** | `LocalizationManager.shared` for runtime language switching |
| **Strategy** | Pluggable diff algorithm in `WordDiffEngine` |

### Data Flow

```
┌──────────────┐    poll     ┌─────────────────┐
│  NSPasteboard │ ◄────────── │ ClipboardMonitor│
│   .general    │             │                 │
└──────┬───────┘             └────────┬────────┘
       │                              │
       │ changeCount                  │ @Published
       │ changed                      │ texts
       ▼                              ▼
┌──────────────┐             ┌─────────────────┐
│  Read Text   │ ────────►   │ WordDiffEngine  │
│  (UTF-8)     │             │                 │
└──────────────┘             └────────┬────────┘
                                      │
                                      │ [LineDiff]
                                      ▼
                             ┌─────────────────┐
                             │   SwiftUI Views │
                             │  PopoverView    │
                             │  DiffDetailView │
                             └─────────────────┘
```

---

## 📁 Project Structure

```
ClipDiff/
├── ClipDiff/
│   ├── App/
│   │   └── AppDelegate.swift              # Application lifecycle & menu bar
│   │
│   ├── Models/
│   │   └── DiffResult.swift               # Data models for diff results
│   │
│   ├── Services/
│   │   ├── ClipboardMonitor.swift         # Clipboard observation service
│   │   ├── DiffEngine.swift               # Line-based Myers diff algorithm
│   │   ├── WordDiffEngine.swift           # Word-level LCS diff algorithm
│   │   ├── LocalizationManager.swift      # Runtime language switching
│   │   └── LoginItemManager.swift         # SMAppService login item management
│   │
│   ├── Views/
│   │   ├── PopoverView.swift              # Menu bar popover UI
│   │   ├── SettingsView.swift             # Settings page UI
│   │   ├── DiffDetailView.swift           # Full comparison window UI
│   │   └── DiffDetailWindowController.swift  # NSWindow management
│   │
│   ├── Resources/
│   │   ├── en.lproj/
│   │   │   └── Localizable.strings        # English translations
│   │   ├── tr.lproj/
│   │   │   └── Localizable.strings        # Turkish translations
│   │   ├── de.lproj/
│   │   │   └── Localizable.strings        # German translations
│   │   └── es.lproj/
│   │       └── Localizable.strings        # Spanish translations
│   │
│   ├── Assets.xcassets/                   # App icons & colors
│   ├── ClipDiffApp.swift                  # @main entry point
│   └── Info.plist                         # App configuration
│
├── ClipDiffTests/
│   └── DiffEngineTests.swift              # Unit tests
│
└── ClipDiff.xcodeproj/                    # Xcode project
```

---

## 🔧 Core Components

### 1. ClipDiffApp.swift

The main entry point using SwiftUI's `App` protocol with AppKit bridge.

```swift
@main
struct ClipDiffApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings { EmptyView() }
    }
}
```

**Key Points:**
- Uses `@NSApplicationDelegateAdaptor` to bridge SwiftUI and AppKit
- No `WindowGroup` - app is menu bar only
- `Settings` scene is a placeholder (required by SwiftUI)

---

### 2. AppDelegate.swift

Manages the menu bar presence, theme, and coordinates all UI components.

```swift
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    let clipboardMonitor = ClipboardMonitor()
}
```

**Responsibilities:**
| Responsibility | Implementation |
|----------------|----------------|
| Menu bar icon | `NSStatusItem` with SF Symbols (doc.on.doc) |
| Popover display | `NSPopover` with SwiftUI content |
| Theme management | `isDarkMode` stored in UserDefaults |
| Window management | Creates/shows `DiffDetailWindowController` |

---

### 3. LocalizationManager.swift

Singleton service for runtime language switching without app restart.

```swift
@MainActor
final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    
    @Published var currentLanguage: String
    
    func string(_ key: String) -> String
}
```

**How it works:**
- Stores selected language in UserDefaults
- Loads appropriate `.lproj` bundle at runtime
- Publishes changes so views update immediately

---

### 4. WordDiffEngine.swift

High-performance word-level diff using LCS (Longest Common Subsequence).

```swift
final class WordDiffEngine {
    func computeSideBySideDiff(oldText: String, newText: String) -> [LineDiff]
}
```

**Output Structure:**
```swift
struct LineDiff {
    let lineNumber: Int
    let oldWords: [WordChange]   // Words for left panel
    let newWords: [WordChange]   // Words for right panel
    let changeType: LineChangeType  // .unchanged, .modified, .added, .removed
}

struct WordChange {
    let text: String
    let type: WordChangeType  // .unchanged, .added, .removed
}
```

---

## 🧮 Diff Algorithm

ClipDiff uses a **two-level diff approach**:

### Level 1: Line Alignment
Uses LCS to align lines between old and new text, with similarity matching for modified lines.

### Level 2: Word-Level Diff
For modified lines, tokenizes into words and computes word-level LCS.

### Why This Approach?

| Approach | Pros | Cons |
|----------|------|------|
| Character-level | Very precise | Too noisy, hard to read |
| Line-level only | Fast | Can't show inline changes |
| **Word-level** | ✅ Best balance | Perfect for text comparison |

### Algorithm Flow

```
Input: "Hello world" → "Hello beautiful world"

Step 1: Tokenize
  Old: ["Hello", " ", "world"]
  New: ["Hello", " ", "beautiful", " ", "world"]

Step 2: LCS of tokens
  LCS: ["Hello", " ", "world"]

Step 3: Mark changes
  Old: [Hello=unchanged, " "=unchanged, world=unchanged]
  New: [Hello=unchanged, " "=unchanged, beautiful=ADDED, " "=ADDED, world=unchanged]

Step 4: Display
  Left:  "Hello world"           (no highlights)
  Right: "Hello ██beautiful██ world"  (green highlight)
```

### Performance Optimizations

1. **Fast Path for Identical Texts**
   ```swift
   if oldText == newText { return unchangedResult }
   ```

2. **Text Normalization**
   ```swift
   // Trim whitespace to avoid line count mismatches
   let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
   ```

3. **Similarity Threshold**
   ```swift
   // Lines >50% similar are treated as modified (word diff)
   // Lines <50% similar are treated as add/remove
   if similarity > 0.5 { return .modified }
   ```

---

## 🌍 Localization

ClipDiff supports **4 languages** with instant switching (no restart required).

### Supported Languages

| Language | Code | Flag | Status |
|----------|------|------|--------|
| English | `en` | 🇺🇸 | ✅ Complete |
| Turkish | `tr` | 🇹🇷 | ✅ Complete |
| German | `de` | 🇩🇪 | ✅ Complete |
| Spanish | `es` | 🇪🇸 | ✅ Complete |

### How Language Switching Works

```swift
// LocalizationManager loads the correct bundle
func updateBundle() {
    if let path = Bundle.main.path(forResource: currentLanguage, ofType: "lproj"),
       let langBundle = Bundle(path: path) {
        bundle = langBundle
    }
    objectWillChange.send()  // Trigger UI refresh
}

// Views use the manager
Text(localization.string("compare_button"))
```

### Adding a New Language

1. Create folder: `Resources/XX.lproj/`
2. Copy `Localizable.strings` from `en.lproj`
3. Translate all strings
4. Add case to `LanguageOption` enum in `SettingsView.swift`

### Example Strings

| Key | English | Turkish | German | Spanish |
|-----|---------|---------|--------|---------|
| `compare_button` | Compare | Karşılaştır | Vergleichen | Comparar |
| `previous_text` | Previous | Önceki | Vorherige | Anterior |
| `current_text` | Current | Şimdiki | Aktuelle | Actual |
| `theme_dark` | Dark | Koyu | Dunkel | Oscuro |

---

## 🔒 Privacy & Security

ClipDiff is designed with privacy as a core principle.

### Data Handling

```
┌─────────────────────────────────────────────┐
│           Privacy Architecture              │
├─────────────────────────────────────────────┤
│                                             │
│  ┌─────────────┐                            │
│  │ Clipboard   │                            │
│  │ (System)    │                            │
│  └──────┬──────┘                            │
│         │ Read only                         │
│         ▼                                   │
│  ┌─────────────┐                            │
│  │   Memory    │ ◄── Only 2 texts stored    │
│  │  (Volatile) │                            │
│  └──────┬──────┘                            │
│         │                                   │
│         ▼                                   │
│  ┌─────────────┐                            │
│  │   Display   │                            │
│  └─────────────┘                            │
│                                             │
│  ❌ No Disk Storage (except settings)       │
│  ❌ No Network Calls                        │
│  ❌ No Analytics                            │
│  ❌ No Tracking                             │
│                                             │
│  ✅ Theme preference saved locally          │
│  ✅ Language preference saved locally       │
│                                             │
└─────────────────────────────────────────────┘
```

### What IS Stored (UserDefaults)

| Key | Purpose |
|-----|---------|
| `isDarkMode` | Theme preference (true/false) |
| `appLanguage` | Selected language code |
| `hasPromptedForLoginItem` | Whether first-launch dialog was shown |
| `loginItemEnabled` | Login item preference (UI sync) |

### What is NOT Stored

- ❌ Clipboard content
- ❌ Comparison history
- ❌ User data
- ❌ Analytics data

---

## 📦 Distribution (DMG)

ClipDiff is designed for DMG-based distribution outside the Mac App Store, while remaining fully App Store–compatible.

### Quick Start: Create DMG

The easiest way to create a distributable DMG is using the included script:

```bash
# 1. Build in Release mode (Xcode)
#    Product → Scheme → Edit Scheme → Set to "Release" → ⌘B

# 2. (Optional) Configure signing and notarization
#    See SETUP_SIGNING.md for detailed instructions
#    Copy .dmg_config.example to .dmg_config and fill in your credentials

# 3. Run the DMG creator script
./create_dmg.sh

# Output: ClipDiff.dmg in the project root directory
```

The script automatically:
- Locates the Release build in DerivedData
- **Signs the app** with Developer ID (if configured)
- Creates a staging area with ClipDiff.app and Applications alias
- Generates a read-only DMG with drag-and-drop install UX
- **Signs the DMG** (if configured)
- **Notarizes the DMG** with Apple (if configured)
- Cleans up all temporary files

**⚠️ Important:** To avoid Gatekeeper warnings for users, you must configure code signing and notarization. See [SETUP_SIGNING.md](SETUP_SIGNING.md) for detailed setup instructions.

### Building for Release

**Option 1: Using Xcode UI**
1. Open `ClipDiff/ClipDiff.xcodeproj`
2. Product → Scheme → Edit Scheme
3. Set Build Configuration to **Release**
4. Build with ⌘B

**Option 2: Using Command Line**
```bash
cd ClipDiff
xcodebuild -scheme ClipDiff -configuration Release build
```

The built app will be in:
```
~/Library/Developer/Xcode/DerivedData/ClipDiff-*/Build/Products/Release/ClipDiff.app
```

### Creating DMG with Native Tools (Manual)

If you prefer manual control, here are the raw `hdiutil` commands:

```bash
# Variables
APP_PATH="/path/to/ClipDiff.app"
DMG_NAME="ClipDiff"
STAGING_DIR="./.dmg_staging"

# 1. Create staging directory
mkdir -p "${STAGING_DIR}/dmg_contents"
cp -R "${APP_PATH}" "${STAGING_DIR}/dmg_contents/"
ln -s /Applications "${STAGING_DIR}/dmg_contents/Applications"

# 2. Create writable DMG from staging folder
hdiutil create \
    -volname "${DMG_NAME}" \
    -srcfolder "${STAGING_DIR}/dmg_contents" \
    -fs HFS+ \
    -format UDRW \
    -size 50m \
    "${STAGING_DIR}/${DMG_NAME}_temp.dmg"

# 3. Mount and configure appearance (optional)
hdiutil attach "${STAGING_DIR}/${DMG_NAME}_temp.dmg" -readwrite

# 4. Convert to read-only compressed DMG
hdiutil detach "/Volumes/${DMG_NAME}"
hdiutil convert \
    "${STAGING_DIR}/${DMG_NAME}_temp.dmg" \
    -format UDRO \
    -o "./${DMG_NAME}.dmg"

# 5. Verify and cleanup
hdiutil verify "./${DMG_NAME}.dmg"
rm -rf "${STAGING_DIR}"
```

### DMG Formats Reference

| Format | Code | Description |
|--------|------|-------------|
| Read-only | `UDRO` | Standard, no compression |
| Compressed | `UDZO` | zlib compression |
| LZFSE | `ULFO` | Apple's modern compression |
| LZMA | `ULMO` | High compression ratio |

### Code Signing & Notarization

**The `create_dmg.sh` script automatically handles signing and notarization** if you configure it. This is **required** to avoid Gatekeeper warnings for users downloading your DMG.

#### Quick Setup

1. **Create configuration file:**
   ```bash
   cp .dmg_config.example .dmg_config
   ```

2. **Edit `.dmg_config`** with your credentials:
   ```bash
   DEVELOPER_ID_NAME="Developer ID Application: Your Name (TEAM_ID)"
   APPLE_ID="your@email.com"
   APPLE_TEAM_ID="TEAM_ID"
   NOTARIZATION_PASSWORD="@keychain:AC_PASSWORD"
   ```

3. **Store App-Specific Password in keychain:**
   ```bash
   xcrun notarytool store-credentials AC_PASSWORD \
     --apple-id "your@email.com" \
     --team-id "TEAM_ID"
   ```

4. **Run the script** - it will automatically sign and notarize:
   ```bash
   ./create_dmg.sh
   ```

See [SETUP_SIGNING.md](SETUP_SIGNING.md) for detailed step-by-step instructions.

#### Manual Signing (Alternative)

If you prefer to sign manually:

```bash
# Sign the app with Developer ID
codesign --force --deep --options runtime \
  --sign "Developer ID Application: Your Name (TEAM_ID)" \
  --timestamp \
  ./ClipDiff.app

# Sign the DMG
codesign --force --sign "Developer ID Application: Your Name (TEAM_ID)" \
  --timestamp ./ClipDiff.dmg

# Notarize
xcrun notarytool submit ./ClipDiff.dmg \
  --apple-id "your@email.com" \
  --team-id "TEAM_ID" \
  --password "@keychain:AC_PASSWORD" \
  --wait

# Staple
xcrun stapler staple ./ClipDiff.dmg
```

### Distribution Checklist

| Step | Command/Action | Status |
|------|----------------|--------|
| Configure signing | Create `.dmg_config` (see SETUP_SIGNING.md) | ☐ |
| Build Release | `xcodebuild -configuration Release` | ☐ |
| Create DMG | `./create_dmg.sh` (auto-signs & notarizes) | ☐ |
| Verify signature | `codesign -dv ClipDiff.dmg` | ☐ |
| Verify notarization | `xcrun stapler validate ClipDiff.dmg` | ☐ |
| Test on clean Mac | Download DMG and install | ☐ |

### Troubleshooting

**"App is damaged" error:**
- Ensure notarization completed successfully
- Check that the stapler succeeded
- Try: `xattr -cr /Applications/ClipDiff.app`

**Login item not working:**
- App must be in `/Applications` (not a subdirectory)
- Check System Settings > General > Login Items
- Verify app is signed with hardened runtime

**Gatekeeper issues:**
- All code must be signed with valid Developer ID
- Notarization must be completed before distribution
- DMG must also be signed and notarized
- **Solution:** Use `./create_dmg.sh` with `.dmg_config` configured (see SETUP_SIGNING.md)

**DMG mount issues:**
- Verify DMG integrity: `hdiutil verify ClipDiff.dmg`
- Check disk space and permissions

---

## 💻 Installation

### From Source

```bash
# Clone repository
git clone https://github.com/yourusername/ClipDiff.git
cd ClipDiff

# Open in Xcode
open ClipDiff/ClipDiff.xcodeproj

# Build and Run (⌘R)
```

### Requirements

- macOS 13.0+ (Ventura)
- Xcode 15.0+
- Swift 5.9+

---

## 🚀 Usage

### Basic Workflow

1. **Launch** - App appears in menu bar as 📄 icon
2. **Copy** - Copy any text (⌘C)
3. **Copy Again** - Copy different text
4. **Click Icon** - View preview in popover
5. **Compare** - Click "Compare" for detailed side-by-side diff

### Menu Bar Icon

The icon (`doc.on.doc`) automatically adapts to your system's menu bar appearance:
- Dark menu bar → White icon
- Light menu bar → Black icon

### Settings

Access settings by clicking the ⚙️ gear icon in the popover, or right-click the menu bar icon:

| Setting | Options |
|---------|---------|
| Start at Login | Enable/disable auto-start on macOS login |
| Theme | Light ↔ Dark toggle |
| Language | 🇺🇸 English, 🇹🇷 Türkçe, 🇩🇪 Deutsch, 🇪🇸 Español |

### First-Launch Experience

On first launch, ClipDiff asks if you'd like it to start automatically:
- **Yes** - Registers as a login item via `SMAppService`
- **No Thanks** - Does nothing, never asks again
- You can always change this later in Settings

### Diff Detail Window

- **Resizable** - Drag edges to resize
- **Side-by-side** - Old text left, new text right
- **Word highlighting** - Only changed words are colored
- **Line numbers** - Easy reference

---

## 🧪 Testing

### Unit Tests

```bash
# Run tests from command line
xcodebuild test \
  -scheme ClipDiff \
  -destination 'platform=macOS'

# Or in Xcode: ⌘U
```

### Test Coverage

| Component | Coverage |
|-----------|----------|
| DiffEngine | 95%+ |
| WordDiffEngine | 90%+ |
| DiffResult | 100% |

### Test Cases

```swift
// Empty text tests
func testEmptyTexts_ReturnsEmptyResults()
func testOldTextEmpty_AllLinesAdded()
func testNewTextEmpty_AllLinesRemoved()

// Identical text tests
func testIdenticalTexts_AllLinesUnchanged()

// Word-level diff tests
func testWordAdded_AtEnd()
func testWordAdded_AtBeginning()
func testWordRemoved_InMiddle()
func testMultipleWordsChanged()

// Performance tests
func testPerformance_LargeText()
```

---

## 📋 Requirements

| Requirement | Minimum |
|-------------|---------|
| macOS | 13.0 (Ventura) |
| Xcode | 15.0 |
| Swift | 5.9 |
| Architecture | Apple Silicon / Intel |

---

## 📄 License

```
MIT License

Copyright (c) 2025 Onat Çakır

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## 🙏 Acknowledgments

- [Myers Diff Algorithm Paper](http://www.xmailserver.org/diff2.pdf) - Eugene W. Myers
- [SF Symbols](https://developer.apple.com/sf-symbols/) - Apple Inc.
- SwiftUI & AppKit teams at Apple

---

<p align="center">
  Made with ❤️ for macOS
</p>
