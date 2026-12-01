#!/bin/bash

# Quick build and run script for TokenCountWidget
# Usage: ./run.sh

set -e

echo "🚀 Building and running Token Count Widget..."

# Navigate to project directory
cd "$(dirname "$0")"

# Open in Xcode
if [ -d "TokenCountWidget.xcodeproj" ]; then
    echo "📁 Opening Xcode project..."
    open TokenCountWidget.xcodeproj
    
    echo ""
    echo "✅ Xcode project opened!"
    echo ""
    echo "Next steps:"
    echo "  1. In Xcode, select 'Product' → 'Build' (⌘B)"
    echo "  2. Or press ⌘R to build and run"
    echo "  3. The app will appear in your menu bar"
    echo ""
    echo "Note: The app runs as a menu bar accessory (no dock icon)"
else
    echo "❌ Xcode project not found"
    exit 1
fi