import CoreServices
import Foundation
let word = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""
let range = CFRange(location: 0, length: (word as NSString).length)
if let def = DCSCopyTextDefinition(nil, word as CFString, range)?.takeRetainedValue() {
    print(def as String)
} else {
    exit(1)
}
