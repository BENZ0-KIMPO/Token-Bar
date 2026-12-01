#!/bin/bash

# Build script for TokenCountWidget
# Uses swiftc to compile a standalone executable

set -e

echo "🔨 Building Token Count Widget (Accessibility API version)..."

cd "$(dirname "$0")"

# Check if swiftc is available
if ! command -v swiftc &> /dev/null; then
    echo "❌ swiftc not found. Please install Xcode Command Line Tools:"
    echo "   xcode-select --install"
    exit 1
fi

# Compile the Swift sources
echo "📝 Compiling Swift sources..."
swiftc -o TokenCountWidget Sources/main.swift

if [ $? -eq 0 ]; then
    echo "✅ Build successful!"
    echo "📦 Executable: TokenCountWidget"
    echo ""
    echo "This version reads context tokens from LM Studio Bionic's GUI"
    echo "using macOS Accessibility API."
    echo ""
    echo "To run:"
    echo "  ./TokenCountWidget"
    echo ""
    echo "Note: First launch will prompt for Accessibility permissions"
    echo ""
    echo "To install to Applications:"
    echo "  cp TokenCountWidget /Applications/"
else
    echo "❌ Build failed"
    exit 1
fi