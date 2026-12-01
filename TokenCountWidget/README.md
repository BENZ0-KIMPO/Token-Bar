# Token Count Widget for LM Studio Bionic

A native macOS menu bar widget that reads **real-time context token counts** directly from the LM Studio Bionic GUI.

## Features

- ✅ **Reads from GUI directly** - Uses macOS Accessibility API to read the "Context:" counter from LM Studio Bionic's interface
- ✅ **Auto-updates every 5 seconds** - Continuously monitors the GUI for context token changes
- ✅ **Bionic status detection** - Only shows data when Bionic.app is running
- ✅ **Raw token display** - Shows total context token count as a simple number
- ✅ **Dropdown menu** - Click to access control options
- ✅ **Native macOS UI** - Built with pure AppKit (no third-party frameworks)
- ✅ **Background operation** - Runs as a menu bar accessory (no dock icon)

## How It Works

The widget uses **macOS Accessibility API** to scan LM Studio Bionic's UI hierarchy and find elements containing "Context:" text (the counter shown in the bottom right corner of the GUI).

**Tracking Method:**
- Scans all LM Studio Bionic windows via Accessibility API
- Looks for text elements containing "Context: [number]"
- Extracts and displays the total context token count

## Requirements

- macOS 13.0 (Ventura) or later
- Xcode Command Line Tools installed
- LM Studio Bionic running (GUI must be visible)
- **Accessibility permission** required (app will prompt on first run)

## Building

### Quick Build

```bash
cd TokenCountWidget
./build.sh
```

### Manual Build

```bash
cd TokenCountWidget
swiftc -o TokenCountWidget Sources/main.swift
```

## Installation

```bash
cp TokenCountWidget /Applications/
```

## Usage

1. **Launch the widget** - Run `./TokenCountWidget` or open from Applications
2. **Grant Accessibility Permission** - macOS will prompt for permission to control LM Studio Bionic
3. **Menu bar icon** - A status icon appears showing:
   - 🟢 12345 = Bionic running with 12,345 context tokens
   - ⚪ 0 = Bionic not running or no context found
4. **Click the icon** - Opens dropdown menu with:
   - **Manual Reload** - Force refresh context count from GUI
   - **Force Restart** - Restart the widget's polling timer
   - **Force Close Widget** - Quit the application

## Project Structure

```
TokenCountWidget/
├── Sources/
│   └── main.swift           # Complete app implementation
├── build.sh                 # Build script
├── README.md                # This file
└── TokenCountWidget         # Compiled executable (after build)
```

## Accessibility Permissions

The widget requires **Accessibility permissions** to read LM Studio Bionic's UI:

1. First launch will prompt for permission
2. If denied, go to: **System Settings → Privacy & Security → Accessibility**
3. Add `TokenCountWidget` to the allowed list

## Troubleshooting

### Widget shows "0" tokens
- Ensure LM Studio Bionic is **open and visible** (not just running in background)
- The widget reads from the **GUI**, so the app window must be accessible
- Grant Accessibility permissions in System Settings
- Try clicking "Manual Reload" in the dropdown menu

### Accessibility permission issues
- Go to **System Settings → Privacy & Security → Accessibility**
- Ensure LM Studio Bionic is listed and checked
- Try removing and re-adding TokenCountWidget to the list

### Build errors
- Ensure Xcode Command Line Tools are installed: `xcode-select --install`
- Verify swiftc is available: `which swiftc`

## Development Notes

### Accessibility API Method

The widget uses `AXUIElement` to traverse LM Studio Bionic's UI tree:

1. Get Bionic's application element via `AXUIElementCreateApplication(pid)`
2. Retrieve all windows via `kAXWindowsAttribute`
3. Recursively search each window for text elements
4. Extract "Context:" numbers from `kAXValueAttribute`

### Pattern Matched

```
Context: 12,345
```

Extracts: `12345` (total context tokens)

## Future Enhancements

- [ ] Sum multiple context counters if multiple chats are open
- [ ] Track context window usage percentage
- [ ] Support for cloud (ZDR) model credit tracking
- [ ] Customizable polling interval
- [ ] Notification when context is nearly full

## License

MIT License - Feel free to modify and distribute.

---

*Built for LM Studio Bionic MacOS - Context Token Counting via Accessibility API*
*Last updated: 2026-12-01*

## Quick Start

```bash
# Build, run, and test in one command
cd TokenCountWidget && ./build.sh && ./TokenCountWidget
```

The app will appear in your menu bar and start reading context tokens from LM Studio Bionic's GUI!