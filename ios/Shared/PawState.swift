import Foundation

struct PawState {
    private(set) var leftUntil: TimeInterval = 0
    private(set) var rightUntil: TimeInterval = 0
    private(set) var key = ""
    private(set) var highlightUntil: TimeInterval = 0
    static let leftKeys = Set("12345qwertasdfgzxcv".map(String.init))

    mutating func press(_ input: String, at time: TimeInterval, highlight: Bool = true) {
        let normalized = input == " " ? "space" : input == "\n" ? "enter" : input.lowercased()
        if highlight {
            key = normalized
            highlightUntil = time + 0.12
        }
        if input == " " {
            leftUntil = time + 0.1
            rightUntil = time + 0.1
        } else if Self.leftKeys.contains(normalized) {
            leftUntil = time + 0.1
        } else {
            rightUntil = time + 0.1
        }
    }
}
