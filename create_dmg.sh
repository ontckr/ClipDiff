#!/bin/bash

#===============================================================================
# ClipDiff DMG Creator
#===============================================================================
# Creates a distributable DMG installer for ClipDiff using native macOS tools.
#
# Usage:
#   ./create_dmg.sh [path-to-ClipDiff.app]
#
# If no path is provided, the script will look in the default DerivedData location.
#
# Output:
#   ClipDiff.dmg in the project root directory (same level as this script)
#===============================================================================

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
DMG_NAME="ClipDiff"
VOLUME_NAME="ClipDiff"
DMG_FILENAME="${DMG_NAME}.dmg"

# Get script directory (project root)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}"

# Temporary directory for staging
STAGING_DIR="${SCRIPT_DIR}/.dmg_staging"
DMG_TEMP="${STAGING_DIR}/${DMG_NAME}_temp.dmg"

#-------------------------------------------------------------------------------
# Functions
#-------------------------------------------------------------------------------

print_step() {
    echo -e "${GREEN}==>${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}Warning:${NC} $1"
}

print_error() {
    echo -e "${RED}Error:${NC} $1"
}

cleanup() {
    print_step "Cleaning up temporary files..."
    
    # Detach any mounted volumes with our name
    if mount | grep -q "/Volumes/${VOLUME_NAME}"; then
        hdiutil detach "/Volumes/${VOLUME_NAME}" -quiet 2>/dev/null || true
    fi
    
    # Remove staging directory
    if [ -d "${STAGING_DIR}" ]; then
        rm -rf "${STAGING_DIR}"
    fi
}

# Trap to ensure cleanup on exit
trap cleanup EXIT

find_app() {
    local app_path="$1"
    
    # If path provided, use it
    if [ -n "$app_path" ] && [ -d "$app_path" ]; then
        echo "$app_path"
        return 0
    fi
    
    # Try common DerivedData locations
    local derived_data_paths=(
        "${HOME}/Library/Developer/Xcode/DerivedData"
    )
    
    for dd_path in "${derived_data_paths[@]}"; do
        if [ -d "$dd_path" ]; then
            # Find ClipDiff-* directories and look for Release build
            local found=$(find "$dd_path" -maxdepth 5 -path "*/Build/Products/Release/ClipDiff.app" -type d 2>/dev/null | head -1)
            if [ -n "$found" ]; then
                echo "$found"
                return 0
            fi
        fi
    done
    
    return 1
}

#-------------------------------------------------------------------------------
# Main Script
#-------------------------------------------------------------------------------

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║              ClipDiff DMG Installer Creator                  ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Step 1: Find the app
print_step "Locating ClipDiff.app..."

APP_PATH=$(find_app "$1" || echo "")

if [ -z "$APP_PATH" ] || [ ! -d "$APP_PATH" ]; then
    print_error "Could not find ClipDiff.app"
    echo ""
    echo "Please build the app in Release mode first:"
    echo ""
    echo "  Option 1 - Using Xcode:"
    echo "    1. Open ClipDiff.xcodeproj"
    echo "    2. Select Product > Scheme > Edit Scheme"
    echo "    3. Set Build Configuration to 'Release'"
    echo "    4. Build with ⌘B"
    echo ""
    echo "  Option 2 - Using command line:"
    echo "    cd ${SCRIPT_DIR}/ClipDiff"
    echo "    xcodebuild -scheme ClipDiff -configuration Release build"
    echo ""
    echo "Then run this script again, or provide the path:"
    echo "    ./create_dmg.sh /path/to/ClipDiff.app"
    echo ""
    exit 1
fi

echo "   Found: ${APP_PATH}"

# Verify it's a valid app bundle
if [ ! -f "${APP_PATH}/Contents/Info.plist" ]; then
    print_error "Invalid app bundle: missing Info.plist"
    exit 1
fi

# Step 2: Create staging directory
print_step "Creating staging directory..."
cleanup  # Clean any previous runs
mkdir -p "${STAGING_DIR}/dmg_contents"

# Step 3: Copy app to staging
print_step "Copying ClipDiff.app to staging area..."
cp -R "${APP_PATH}" "${STAGING_DIR}/dmg_contents/"

# Step 4: Create Applications symlink (alias)
print_step "Creating Applications shortcut..."
ln -s /Applications "${STAGING_DIR}/dmg_contents/Applications"

# Step 5: Calculate required size
print_step "Calculating DMG size..."
APP_SIZE=$(du -sm "${STAGING_DIR}/dmg_contents" | cut -f1)
# Add 20% buffer for filesystem overhead
DMG_SIZE=$((APP_SIZE + APP_SIZE / 5 + 10))
echo "   App size: ${APP_SIZE}MB, DMG size: ${DMG_SIZE}MB"

# Step 6: Create temporary writable DMG
print_step "Creating temporary DMG..."
hdiutil create \
    -volname "${VOLUME_NAME}" \
    -srcfolder "${STAGING_DIR}/dmg_contents" \
    -fs HFS+ \
    -fsargs "-c c=64,a=16,e=16" \
    -format UDRW \
    -size "${DMG_SIZE}m" \
    "${DMG_TEMP}" \
    -quiet

# Step 7: Mount the DMG to set properties
print_step "Configuring DMG appearance..."
hdiutil attach "${DMG_TEMP}" -readwrite -noverify -quiet

# Set Finder view options using AppleScript
osascript << EOF
tell application "Finder"
    tell disk "${VOLUME_NAME}"
        open
        
        -- Set view options
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        
        -- Set window size and position
        set bounds of container window to {100, 100, 640, 400}
        
        -- Set icon view options
        set opts to icon view options of container window
        set icon size of opts to 80
        set arrangement of opts to not arranged
        
        -- Position icons
        set position of item "ClipDiff.app" of container window to {140, 150}
        set position of item "Applications" of container window to {400, 150}
        
        -- Close and reopen to apply
        close
        open
        
        -- Update and close
        update without registering applications
        delay 1
        close
    end tell
end tell
EOF

# Ensure Finder releases the disk
sync

# Step 8: Detach the DMG
print_step "Finalizing DMG layout..."
hdiutil detach "/Volumes/${VOLUME_NAME}" -quiet

# Step 9: Convert to compressed, read-only DMG
print_step "Converting to read-only compressed DMG..."

# Remove existing DMG if present
if [ -f "${OUTPUT_DIR}/${DMG_FILENAME}" ]; then
    print_warning "Removing existing ${DMG_FILENAME}"
    rm -f "${OUTPUT_DIR}/${DMG_FILENAME}"
fi

hdiutil convert \
    "${DMG_TEMP}" \
    -format UDRO \
    -o "${OUTPUT_DIR}/${DMG_FILENAME}" \
    -quiet

# Step 10: Verify the DMG
print_step "Verifying DMG integrity..."
hdiutil verify "${OUTPUT_DIR}/${DMG_FILENAME}" -quiet

# Get final file size
FINAL_SIZE=$(du -h "${OUTPUT_DIR}/${DMG_FILENAME}" | cut -f1)

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    DMG Created Successfully!                  ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
echo "   Output: ${OUTPUT_DIR}/${DMG_FILENAME}"
echo "   Size:   ${FINAL_SIZE}"
echo ""
echo "To test the DMG:"
echo "   open ${OUTPUT_DIR}/${DMG_FILENAME}"
echo ""
echo "For distribution, consider signing and notarizing:"
echo "   codesign --sign \"Developer ID Application: NAME (TEAM_ID)\" ${DMG_FILENAME}"
echo "   xcrun notarytool submit ${DMG_FILENAME} --apple-id EMAIL --team-id TEAM_ID --password @keychain:AC_PASSWORD --wait"
echo "   xcrun stapler staple ${DMG_FILENAME}"
echo ""

