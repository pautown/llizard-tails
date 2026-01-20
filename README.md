# llizard-tails

Little scripts that help you escape the fear of doing things incorrectly.

Building custom firmware, setting up development environments, and working with hardware can feel intimidating. These scripts are here to guide you through it safely, one step at a time.

## Philosophy

Every llizard has a tail that helps it balance and escape danger. These scripts are the tails for llizardOS - they help you maintain balance when navigating complex setups, and escape the paralysis that comes from fear of breaking things.

**You can't break anything permanently.** These scripts are designed to be:
- **Safe** - They check prerequisites before making changes
- **Transparent** - They tell you exactly what they're doing
- **Reversible** - Nothing is permanent; you can always start fresh
- **Educational** - Read the source; learn what's happening

## Scripts

### `environment_create.sh`

**Creates the complete llizardOS development environment from scratch.**

This script sets up everything you need to build llizardOS firmware images for the Spotify CarThing. It handles the complexity so you don't have to worry about:

- Which repositories to clone
- How they connect to each other
- Build configurations and cross-compilation
- Where files need to go

#### What It Does

1. **Checks dependencies** - Verifies you have git, cmake, Go, and ARM cross-compiler installed
2. **Clones all repositories**:
   - `llizardOS` - The main firmware build system
   - `llizard` - The GUI framework (raylib/C)
   - `mercury` - BLE client daemon (Go)
   - `janus` - Android companion app
   - `salamander` - Desktop plugin manager
   - `salamanders` - Plugin resources and data
3. **Initializes submodules** - Sets up raylib, raygui, and hiredis in llizard
4. **Builds everything**:
   - Desktop build (for testing)
   - ARM cross-compile build (for CarThing)
   - Mercury Go binary (for BLE communication)
5. **Installs to llizardOS** - Copies all binaries, plugins, and data to the right places
6. **Verifies the setup** - Confirms everything is ARM architecture and in place

#### Usage

```bash
# Download the script
curl -O https://raw.githubusercontent.com/pautown/llizard-tails/main/environment_create.sh
chmod +x environment_create.sh

# Run it (creates ./llizard_env by default)
./environment_create.sh

# Or specify a custom directory
./environment_create.sh /path/to/my/workspace
```

#### Prerequisites

You'll need these installed first:

```bash
# Ubuntu/Debian
sudo dpkg --add-architecture armhf
sudo apt update
sudo apt install git cmake golang pkg-config \
    gcc-arm-linux-gnueabihf g++-arm-linux-gnueabihf \
    libwebp-dev libwebp-dev:armhf
```

#### What You Get

```
llizard_env/
├── llizardOS/          # Firmware build system (ready to build!)
│   └── resources/
│       └── llizardgui/
│           ├── bins/
│           │   ├── llizardGUI    # ARM GUI binary
│           │   ├── janus         # ARM BLE daemon
│           │   └── plugins/      # 13 ARM plugin .so files
│           └── data/
│               ├── fonts/        # UI fonts
│               ├── flashcards/   # Question data
│               └── millionaire/  # Question data
├── llizard/            # GUI source (with desktop + ARM builds)
├── mercury/            # BLE client source (with ARM build)
├── janus/              # Android app source
├── salamander/         # Plugin manager source
└── salamanders/        # Plugin resources
```

#### After Running

To build the actual firmware image:

```bash
cd llizard_env/llizardOS

# Download stock files (required, needs sudo for mounting)
cd resources/stock-files && sudo ./download.sh && cd ../..

# Build via Docker
just docker-qemu    # Set up ARM emulation (x86_64 hosts only)
just docker-run     # Build the image

# Your image will be in: llizardOS/output/
```

## Contributing

Have a script that helps others escape their fears? PRs welcome!

Guidelines:
- Scripts should be self-contained and well-commented
- Always check prerequisites before making changes
- Provide clear feedback about what's happening
- Be safe - never assume, always verify

## Related Projects

- [llizardOS](https://github.com/pautown/llizardOS) - Native firmware for Spotify CarThing
- [llizard](https://github.com/pautown/llizard) - Plugin-based GUI framework
- [mercury](https://github.com/pautown/mercury) - BLE client daemon
- [janus](https://github.com/pautown/janus) - Android companion app
- [salamander](https://github.com/pautown/salamander) - Desktop plugin manager
- [salamanders](https://github.com/pautown/salamanders) - Plugin resources

## License

why would there be a license for any of this? lol

---

> "The llizard's tail isn't just for show - it's how they keep their balance and escape danger. These scripts are your tail."
