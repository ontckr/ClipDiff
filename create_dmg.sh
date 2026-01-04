#!/bin/bash

#===============================================================================
# ClipDiff DMG Creator
#===============================================================================
# Creates a distributable DMG installer for ClipDiff using native macOS tools.
# Automatically signs and notarizes the app and DMG if credentials are configured.
#
# Usage:
#   ./create_dmg.sh [path-to-ClipDiff.app] [--skip-signing] [--skip-notarization]
#
# Environment variables (optional):
#   DEVELOPER_ID_NAME - Full name of Developer ID certificate (e.g., "Developer ID Application: Your Name (TEAM_ID)")
#   APPLE_ID - Apple ID for notarization
#   APPLE_TEAM_ID - Team ID for notarization
#   NOTARIZATION_PASSWORD - App-specific password (or use @keychain:AC_PASSWORD)
#
# Configuration file:
#   Create .dmg_config in project root with:
#     DEVELOPER_ID_NAME="Developer ID Application: Your Name (TEAM_ID)"
#     APPLE_ID="your@email.com"
#     APPLE_TEAM_ID="TEAM_ID"
#     NOTARIZATION_PASSWORD="@keychain:AC_PASSWORD"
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

# Signing and notarization flags
SKIP_SIGNING=false
SKIP_NOTARIZATION=false

# Load configuration from .dmg_config if it exists
CONFIG_FILE="${SCRIPT_DIR}/.dmg_config"
if [ -f "${CONFIG_FILE}" ]; then
    source "${CONFIG_FILE}"
fi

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

check_app_signing() {
    local app_path="$1"
    if codesign -dv "${app_path}" 2>&1 | grep -q "code object is not signed"; then
        return 1  # Not signed
    else
        return 0  # Signed
    fi
}

sign_app() {
    local app_path="$1"
    local sign_identity="$2"
    
    if [ -z "$sign_identity" ]; then
        print_error "No signing identity provided"
        return 1
    fi
    
    print_step "Signing ClipDiff.app with ${sign_identity}..."
    
    # Remove any existing signatures
    codesign --remove-signature "${app_path}" 2>/dev/null || true
    
    # Sign with hardened runtime
    if codesign --force --deep --options runtime \
        --sign "${sign_identity}" \
        --timestamp \
        "${app_path}"; then
        print_step "App signed successfully"
        
        # Verify signature
        if codesign -vv --deep --strict "${app_path}" 2>&1 | grep -q "valid on disk"; then
            print_step "Signature verified"
            return 0
        else
            print_warning "Signature verification failed"
            return 1
        fi
    else
        print_error "Failed to sign app"
        return 1
    fi
}

sign_dmg() {
    local dmg_path="$1"
    local sign_identity="$2"
    
    if [ -z "$sign_identity" ]; then
        print_error "No signing identity provided"
        return 1
    fi
    
    print_step "Signing DMG with ${sign_identity}..."
    
    if codesign --force --sign "${sign_identity}" \
        --timestamp \
        "${dmg_path}"; then
        print_step "DMG signed successfully"
        return 0
    else
        print_error "Failed to sign DMG"
        return 1
    fi
}

notarize_dmg() {
    local dmg_path="$1"
    local apple_id="$2"
    local team_id="$3"
    local password="$4"
    
    if [ -z "$apple_id" ] || [ -z "$team_id" ] || [ -z "$password" ]; then
        print_warning "Notarization skipped: missing credentials"
        return 1
    fi
    
    print_step "Submitting DMG for notarization..."
    print_step "This may take a few minutes..."
    
    local submission_output
    submission_output=$(xcrun notarytool submit "${dmg_path}" \
        --apple-id "${apple_id}" \
        --team-id "${team_id}" \
        --password "${password}" \
        --wait 2>&1)
    
    if echo "$submission_output" | grep -q "status: Accepted"; then
        print_step "Notarization accepted!"
        
        print_step "Stapling notarization ticket..."
        if xcrun stapler staple "${dmg_path}"; then
            print_step "Notarization ticket stapled successfully"
            return 0
        else
            print_warning "Failed to staple ticket"
            return 1
        fi
    else
        print_error "Notarization failed:"
        echo "$submission_output"
        return 1
    fi
}

find_signing_identity() {
    # Try to find Developer ID Application certificate (preferred)
    local identity
    identity=$(security find-identity -v -p codesigning 2>/dev/null | \
        grep "Developer ID Application" | \
        head -1 | \
        sed -E 's/.*"([^"]+)".*/\1/')
    
    if [ -n "$identity" ]; then
        echo "$identity"
        return 0
    fi
    
    # Fallback: Try Apple Distribution (may work but not recommended for non-App Store)
    identity=$(security find-identity -v -p codesigning 2>/dev/null | \
        grep "Apple Distribution" | \
        head -1 | \
        sed -E 's/.*"([^"]+)".*/\1/')
    
    if [ -n "$identity" ]; then
        echo "$identity"
        return 0
    fi
    
    return 1
}

#-------------------------------------------------------------------------------
# Main Script
#-------------------------------------------------------------------------------

# Parse command line arguments
APP_PATH_ARG=""
while [[ $# -gt 0 ]]; do
    case $1 in
        --skip-signing)
            SKIP_SIGNING=true
            shift
            ;;
        --skip-notarization)
            SKIP_NOTARIZATION=true
            shift
            ;;
        *)
            APP_PATH_ARG="$1"
            shift
            ;;
    esac
done

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║              ClipDiff DMG Installer Creator                  ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Step 1: Find the app
print_step "Locating ClipDiff.app..."

APP_PATH=$(find_app "$APP_PATH_ARG" || echo "")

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
APP_COPY="${STAGING_DIR}/dmg_contents/ClipDiff.app"

# Step 3.5: Sign the app if needed and get signing identity for DMG
SIGNING_IDENTITY=""
if [ "$SKIP_SIGNING" = false ]; then
    # Check if app is already signed
    if check_app_signing "${APP_COPY}"; then
        print_step "App is already signed"
        
        # Extract signing identity from app for DMG signing
        if [ -n "$DEVELOPER_ID_NAME" ]; then
            SIGNING_IDENTITY="$DEVELOPER_ID_NAME"
        else
            # Try to find the identity used to sign the app
            app_identity=$(codesign -dvv "${APP_COPY}" 2>&1 | grep -E "^Authority" | head -1 | sed -E 's/^Authority=([^:]+).*/\1/')
            
            if [ -n "$app_identity" ]; then
                # Find matching certificate
                SIGNING_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | \
                    grep "$app_identity" | \
                    head -1 | \
                    sed -E 's/.*"([^"]+)".*/\1/')
            fi
            
            # If not found, try to find any Developer ID or Apple Distribution
            if [ -z "$SIGNING_IDENTITY" ]; then
                SIGNING_IDENTITY=$(find_signing_identity || echo "")
            fi
        fi
        
        if [ -n "$SIGNING_IDENTITY" ]; then
            echo "   Found signing identity for DMG: ${SIGNING_IDENTITY}"
        fi
    else
        # App is not signed, try to sign it
        # Try to find signing identity
        if [ -n "$DEVELOPER_ID_NAME" ]; then
            SIGNING_IDENTITY="$DEVELOPER_ID_NAME"
        else
            SIGNING_IDENTITY=$(find_signing_identity || echo "")
        fi
        
        if [ -n "$SIGNING_IDENTITY" ]; then
            # Check if using Apple Distribution (warn user)
            if echo "$SIGNING_IDENTITY" | grep -q "Apple Distribution"; then
                print_warning "Using Apple Distribution certificate (not ideal for non-App Store distribution)"
                print_warning "For best results, create a Developer ID Application certificate:"
                print_warning "  Xcode → Settings → Accounts → Manage Certificates → + → Developer ID Application"
            fi
            
            if sign_app "${APP_COPY}" "${SIGNING_IDENTITY}"; then
                echo "   Using identity: ${SIGNING_IDENTITY}"
            else
                print_warning "App signing failed, continuing without signature"
                print_warning "Users may see Gatekeeper warnings"
                SIGNING_IDENTITY=""
            fi
        else
            print_warning "No Developer ID or Apple Distribution certificate found"
            print_warning "App will not be signed - users may see Gatekeeper warnings"
            print_warning "To sign: Create Developer ID Application certificate in Xcode"
            print_warning "  Xcode → Settings → Accounts → Manage Certificates → + → Developer ID Application"
        fi
    fi
else
    print_step "Skipping app signing (--skip-signing flag)"
fi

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

# Step 10: Sign the DMG if we have a signing identity
if [ "$SKIP_SIGNING" = false ] && [ -n "$SIGNING_IDENTITY" ]; then
    if ! sign_dmg "${OUTPUT_DIR}/${DMG_FILENAME}" "${SIGNING_IDENTITY}"; then
        print_warning "DMG signing failed, but DMG was created"
    fi
fi

# Step 11: Notarize the DMG if credentials are available
if [ "$SKIP_NOTARIZATION" = false ] && [ -n "$SIGNING_IDENTITY" ]; then
    if [ -n "$APPLE_ID" ] && [ -n "$APPLE_TEAM_ID" ] && [ -n "$NOTARIZATION_PASSWORD" ]; then
        if notarize_dmg "${OUTPUT_DIR}/${DMG_FILENAME}" "${APPLE_ID}" "${APPLE_TEAM_ID}" "${NOTARIZATION_PASSWORD}"; then
            print_step "DMG is signed and notarized - ready for distribution!"
        else
            print_warning "Notarization failed, but DMG was created"
            print_warning "Users may see Gatekeeper warnings"
        fi
    else
        print_warning "Notarization skipped: missing credentials"
        print_warning "Set APPLE_ID, APPLE_TEAM_ID, and NOTARIZATION_PASSWORD in .dmg_config"
    fi
else
    if [ "$SKIP_NOTARIZATION" = true ]; then
        print_step "Skipping notarization (--skip-notarization flag)"
    fi
fi

# Step 12: Verify the DMG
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

# Check signing status
if [ -n "$SIGNING_IDENTITY" ]; then
    if codesign -dv "${OUTPUT_DIR}/${DMG_FILENAME}" 2>&1 | grep -q "code object is not signed"; then
        echo "   Status: ⚠️  Not signed"
    else
        echo "   Status: ✅ Signed"
    fi
else
    echo "   Status: ⚠️  Not signed"
fi

# Check notarization status
if xcrun stapler validate "${OUTPUT_DIR}/${DMG_FILENAME}" 2>/dev/null | grep -q "The validate action worked"; then
    echo "   Notarization: ✅ Notarized"
else
    echo "   Notarization: ⚠️  Not notarized"
fi

echo ""
echo "To test the DMG:"
echo "   open ${OUTPUT_DIR}/${DMG_FILENAME}"
echo ""

if [ -z "$SIGNING_IDENTITY" ] || [ -z "$APPLE_ID" ]; then
    echo "⚠️  To avoid Gatekeeper warnings, configure signing and notarization:"
    echo ""
    echo "1. Create .dmg_config file in project root:"
    echo "   DEVELOPER_ID_NAME=\"Developer ID Application: Your Name (TEAM_ID)\""
    echo "   APPLE_ID=\"your@email.com\""
    echo "   APPLE_TEAM_ID=\"TEAM_ID\""
    echo "   NOTARIZATION_PASSWORD=\"@keychain:AC_PASSWORD\""
    echo ""
    echo "2. Create App-Specific Password:"
    echo "   https://appleid.apple.com → Sign-In and Security → App-Specific Passwords"
    echo "   Add password to keychain:"
    echo "   xcrun notarytool store-credentials AC_PASSWORD --apple-id YOUR_EMAIL --team-id TEAM_ID"
    echo ""
fi
echo ""

