import Foundation

let plistPath = "Info.plist"
let outputDir = FileManager.default.currentDirectoryPath + "/build"

// Create output directory
try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

// Read the plist
let plistContent = try String(contentsOfFile: plistPath, encoding: .utf8)

// For now, just output a message
// The actual embedding is done via linker flags in swiftc
print("Info.plist ready for embedding")
