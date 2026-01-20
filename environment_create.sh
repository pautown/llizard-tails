#!/bin/bash
#
# environment_create.sh
# Creates the complete llizardOS image building environment
#
# This script clones all necessary repositories, initializes submodules,
# builds ARM binaries, and sets up the directory structure needed to
# build llizardOS firmware images for the Spotify CarThing.
#
# Usage: ./environment_create.sh [target_directory]
#        Default target: ./llizard_env
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "\n${CYAN}========================================${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}========================================${NC}\n"
}

# Target directory
TARGET_DIR="${1:-./llizard_env}"
TARGET_DIR=$(realpath "$TARGET_DIR")

echo -e "${GREEN}"
echo "  _      _      _                  _  ____   _____ "
echo " | |    | |    (_)                | |/ __ \ / ____|"
echo " | |    | |     _ ______ _ _ __ __| | |  | | (___  "
echo " | |    | |    | |_  / _\` | '__/ _\` | |  | |\___ \ "
echo " | |____| |____| |/ / (_| | | | (_| | |__| |____) |"
echo " |______|______|_/___\__,_|_|  \__,_|\____/|_____/ "
echo "                                                    "
echo -e "${NC}"
echo "  Environment Setup Script"
echo "  Target: $TARGET_DIR"
echo ""

# Check dependencies
log_step "Checking Dependencies"

MISSING_DEPS=()

check_cmd() {
    if ! command -v "$1" &> /dev/null; then
        MISSING_DEPS+=("$1")
        return 1
    fi
    return 0
}

check_cmd git && log_info "git: $(git --version | head -1)"
check_cmd cmake && log_info "cmake: $(cmake --version | head -1)"
check_cmd go && log_info "go: $(go version)"
check_cmd arm-linux-gnueabihf-gcc && log_info "arm-gcc: $(arm-linux-gnueabihf-gcc --version | head -1)"
check_cmd pkg-config && log_info "pkg-config: found"
check_cmd patchelf && log_info "patchelf: $(patchelf --version)"

# Check for libwebp-dev
if ! pkg-config --exists libwebp 2>/dev/null; then
    MISSING_DEPS+=("libwebp-dev")
else
    log_info "libwebp: $(pkg-config --modversion libwebp)"
fi

# Check for ARM libwebp
if [ ! -f /usr/lib/arm-linux-gnueabihf/libwebp.so ] && [ ! -f /usr/lib/arm-linux-gnueabihf/libwebp.a ]; then
    MISSING_DEPS+=("libwebp-dev:armhf")
fi

if [ ${#MISSING_DEPS[@]} -gt 0 ]; then
    log_error "Missing dependencies: ${MISSING_DEPS[*]}"
    echo ""
    echo "Install missing dependencies with:"
    echo "  sudo apt update"
    echo "  sudo apt install git cmake golang gcc-arm-linux-gnueabihf g++-arm-linux-gnueabihf"
    echo "  sudo apt install libwebp-dev libwebp-dev:armhf pkg-config patchelf"
    echo ""
    echo "For ARM cross-compilation support, you may need to enable armhf architecture:"
    echo "  sudo dpkg --add-architecture armhf"
    echo "  sudo apt update"
    exit 1
fi

log_success "All dependencies found!"

# Create target directory
log_step "Creating Environment Directory"

if [ -d "$TARGET_DIR" ]; then
    log_warn "Directory $TARGET_DIR already exists"
    read -p "Remove and recreate? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "$TARGET_DIR"
    else
        log_error "Aborting. Please choose a different directory or remove existing one."
        exit 1
    fi
fi

mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"
log_success "Created $TARGET_DIR"

# Clone repositories
log_step "Cloning Repositories"

REPOS=(
    "https://github.com/pautown/llizardOS.git"
    "https://github.com/pautown/llizard.git"
    "https://github.com/pautown/mercury.git"
    "https://github.com/pautown/janus.git"
    "https://github.com/pautown/salamander.git"
    "https://github.com/pautown/salamanders.git"
)

for repo in "${REPOS[@]}"; do
    repo_name=$(basename "$repo" .git)
    log_info "Cloning $repo_name..."
    git clone --quiet "$repo"
    log_success "Cloned $repo_name"
done

# Initialize submodules in llizard
log_step "Initializing Git Submodules"

cd "$TARGET_DIR/llizard"
log_info "Initializing llizard submodules (raylib, raygui, hiredis)..."
git submodule update --init --recursive --quiet
log_success "Submodules initialized"

# Set up salamanders symlink
log_step "Setting Up Project Links"

cd "$TARGET_DIR/llizard"
mkdir -p supporting_projects
ln -sf "$TARGET_DIR/salamanders" supporting_projects/salamanders
log_success "Linked salamanders to llizard/supporting_projects/"

# Build llizard for desktop (optional, for testing)
log_step "Building llizard (Desktop)"

cd "$TARGET_DIR/llizard"
mkdir -p build
cd build
log_info "Configuring desktop build..."
cmake .. > /dev/null 2>&1
log_info "Building desktop binaries..."
make -j$(nproc) > /dev/null 2>&1
log_success "Desktop build complete: llizardgui-host + 13 plugins"

# Build llizard for ARM (CarThing)
log_step "Building llizard (ARM Cross-Compile)"

cd "$TARGET_DIR/llizard"
mkdir -p build-armv7-drm
cd build-armv7-drm
log_info "Configuring ARM build..."
cmake -DCMAKE_TOOLCHAIN_FILE=../toolchain-armv7.cmake -DPLATFORM=DRM .. > /dev/null 2>&1
log_info "Building ARM binaries (this may take a while)..."
make -j$(nproc) > /dev/null 2>&1
log_success "ARM build complete: llizardgui-host + 13 plugins (ELF 32-bit ARM)"

# Build mercury (Go BLE client)
log_step "Building mercury (Go BLE Client)"

cd "$TARGET_DIR/mercury"
log_info "Downloading Go dependencies..."
go mod download > /dev/null 2>&1
log_info "Building ARM binary..."
mkdir -p bin
GOOS=linux GOARCH=arm GOARM=7 go build -o bin/mediadash-client ./cmd/mediadash-client 2>/dev/null
log_success "Mercury build complete: mediadash-client (ELF 32-bit ARM, statically linked)"

# Copy binaries to llizardOS resources
log_step "Installing Binaries to llizardOS"

LLIZARDOS_BINS="$TARGET_DIR/llizardOS/resources/llizardgui/bins"
LLIZARDOS_DATA="$TARGET_DIR/llizardOS/resources/llizardgui/data"

# Copy main binaries
log_info "Copying llizardGUI binary..."
cp "$TARGET_DIR/llizard/build-armv7-drm/llizardgui-host" "$LLIZARDOS_BINS/llizardGUI"

log_info "Copying janus (mercury) binary..."
cp "$TARGET_DIR/mercury/bin/mediadash-client" "$LLIZARDOS_BINS/janus"

# Copy plugins
log_info "Copying plugin .so files..."
cp "$TARGET_DIR/llizard/build-armv7-drm/"*.so "$LLIZARDOS_BINS/plugins/"

# Copy plugin data from salamanders
log_info "Copying flashcards questions..."
cp -r "$TARGET_DIR/salamanders/flashcards/questions/"* "$LLIZARDOS_DATA/flashcards/questions/"

log_info "Copying millionaire questions..."
cp -r "$TARGET_DIR/salamanders/millionaire/questions/"* "$LLIZARDOS_DATA/millionaire/questions/"

log_success "All binaries and data installed to llizardOS resources"

# Fix ARM binaries - remove spurious ld-linux-armhf.so.3 NEEDED entries
# This is caused by broken ARM cross-compilation libraries on some build hosts
log_step "Fixing ARM Binaries (patchelf)"

if command -v patchelf &> /dev/null; then
    log_info "Removing ld-linux-armhf.so.3 NEEDED entries from binaries..."

    # Fix main executable
    if readelf -d "$LLIZARDOS_BINS/llizardGUI" 2>/dev/null | grep -q "ld-linux-armhf.so.3"; then
        patchelf --remove-needed ld-linux-armhf.so.3 "$LLIZARDOS_BINS/llizardGUI"
        log_info "  Fixed llizardGUI"
    fi

    # Fix all plugins
    for so in "$LLIZARDOS_BINS/plugins/"*.so; do
        if [ -f "$so" ]; then
            if readelf -d "$so" 2>/dev/null | grep -q "ld-linux-armhf.so.3"; then
                patchelf --remove-needed ld-linux-armhf.so.3 "$so"
                log_info "  Fixed $(basename "$so")"
            fi
        fi
    done

    log_success "Binary patching complete"
else
    log_warn "patchelf not found - skipping binary fixes"
    log_warn "Install with: sudo apt install patchelf"
    log_warn "Binaries may not boot on CarThing if ld-linux-armhf.so.3 NEEDED entry is present"
fi

# Verify installation
log_step "Verifying Installation"

echo ""
echo "Binaries:"
echo "  llizardGUI: $(file "$LLIZARDOS_BINS/llizardGUI" | grep -o 'ARM' && echo ' (OK)' || echo ' (FAIL)')"
echo "  janus:      $(file "$LLIZARDOS_BINS/janus" | grep -o 'ARM' && echo ' (OK)' || echo ' (FAIL)')"

echo ""
echo "Plugins ($(ls "$LLIZARDOS_BINS/plugins/"*.so 2>/dev/null | wc -l) total):"
for so in "$LLIZARDOS_BINS/plugins/"*.so; do
    name=$(basename "$so")
    arch=$(file "$so" | grep -o 'ARM' || echo 'FAIL')
    printf "  %-25s %s\n" "$name" "($arch)"
done

echo ""
echo "Fonts ($(ls "$LLIZARDOS_DATA/fonts/"*.ttf 2>/dev/null | wc -l) total):"
ls "$LLIZARDOS_DATA/fonts/"*.ttf 2>/dev/null | xargs -I{} basename {} | sed 's/^/  /'

echo ""
echo "Plugin Data:"
echo "  flashcards: $(find "$LLIZARDOS_DATA/flashcards/questions" -name '*.json' 2>/dev/null | wc -l) JSON files"
echo "  millionaire: $(find "$LLIZARDOS_DATA/millionaire/questions" -name '*.json' 2>/dev/null | wc -l) JSON files"

# Final summary
log_step "Setup Complete!"

echo -e "${GREEN}"
echo "Environment created successfully at: $TARGET_DIR"
echo ""
echo "Directory structure:"
echo "  $TARGET_DIR/"
echo "  ├── llizardOS/     # Firmware build system"
echo "  ├── llizard/       # GUI framework (raylib/C)"
echo "  ├── mercury/       # BLE client daemon (Go)"
echo "  ├── janus/         # Android companion app"
echo "  ├── salamander/    # Desktop plugin manager"
echo "  └── salamanders/   # Plugin resources"
echo ""
echo "To build the firmware image:"
echo "  cd $TARGET_DIR/llizardOS"
echo "  cd resources/stock-files && sudo ./download.sh && cd ../.."
echo "  just docker-qemu    # Set up ARM emulation (x86_64 only)"
echo "  just docker-run     # Build the image"
echo ""
echo "Output will be in: $TARGET_DIR/llizardOS/output/"
echo -e "${NC}"
