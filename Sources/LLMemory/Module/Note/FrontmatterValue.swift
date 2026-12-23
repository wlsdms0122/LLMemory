//
//  FrontmatterValue.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The forms a field's value can have in a file.
struct FrontmatterValue: Sendable {
    // MARK: - Property
    /// What a line of front matter ends at, and so what no value holds.
    static let lineEnds = CharacterSet(charactersIn: "\n\r")
    
    /// Foundation's decoder takes a comma after the last text, which is no JSON.
    private static let textArray = try! NSRegularExpression(
        pattern: #"^\[[ \t]*(?:(TEXT)[ \t]*(?:,[ \t]*(TEXT)[ \t]*)*)?\]\z"#
            .replacingOccurrences(of: "TEXT", with: #""(?:[^"\\\x00-\x1F]|\\(?:["\\/bfnrt]|u[0-9A-Fa-f]{4}))*""#)
    )
    
    // MARK: - Initializer
    // MARK: - Public
    /// The text less the tabs and spaces at its ends. `CharacterSet.whitespaces` has U+200B in it, which is no space.
    func trimmed(_ text: String) -> String {
        let scalars = text.unicodeScalars.drop(while: isSpace)
        
        guard let last = scalars.lastIndex(where: { scalar in !isSpace(scalar) }) else { return "" }
        
        return String(scalars[...last])
    }
    
    func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        scalar == "\t" || scalar.properties.generalCategory == .spaceSeparator
    }
    
    /// The names of a bracketed list, each once, or nil when the text is no such list.
    func list(_ text: String) -> [String]? {
        let scalars = text.unicodeScalars
        
        guard scalars.count > 1, scalars.first == "[", scalars.last == "]" else { return nil }
        
        return distinct(
            scalars.dropFirst()
                .dropLast()
                .split(separator: ",")
                .map { item in trimmed(String(item)) }
                .filter { item in !item.isEmpty }
        )
    }
    
    /// The items as a bracketed list holds them, or nil when it could not hold one of them.
    func names(_ items: [String]) -> [String]? {
        let names = items.map(trimmed)
        
        guard names.allSatisfy({ name in !name.isEmpty && !name.unicodeScalars.contains(",") && isOneLine(name) }) else {
            return nil
        }
        
        return distinct(names)
    }
    
    /// A text that begins with a bracket is an array of sources, and any other is one source.
    func sources(_ text: String) -> [String]? {
        guard text.unicodeScalars.first == "[" else { return [text] }
        
        let range = NSRange(location: 0, length: (text as NSString).length)
        
        guard Self.textArray.firstMatch(in: text, range: range) != nil,
            let sources = try? JSONDecoder().decode([String].self, from: Data(text.utf8)),
            sources.allSatisfy({ source in !source.isEmpty })
        else {
            return nil
        }
        
        return sources
    }
    
    func bool(_ text: String) -> Bool? {
        switch text {
        case "true": true
        case "false": false
        default: nil
        }
    }
    
    /// A time in digits alone. `Int` takes a sign too.
    func time(_ text: String) -> Int? {
        guard text.utf8.allSatisfy({ byte in (0x30...0x39).contains(byte) }), let time = Int(text), time > 0 else {
            return nil
        }
        
        return time
    }
    
    func isOneLine(_ text: String) -> Bool {
        text.rangeOfCharacter(from: Self.lineEnds) == nil
    }
    
    // MARK: - Private
    private func distinct(_ names: [String]) -> [String] {
        // By what is written, since two strings of one canonical form are equal to Swift.
        var seen = Set<[UInt8]>()
        
        return names.filter { name in seen.insert(Array(name.utf8)).inserted }
    }
}
