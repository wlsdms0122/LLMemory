//
//  Frontmatter.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The form of a note's file: its fields, a line each between two lines of dashes, and then its text.
struct Frontmatter: Sendable {
    private enum Line {
        case blank
        case field(key: String, value: String)
        case other
    }
    
    // MARK: - Property
    /// The keys that mean something here. Any other is a field of the user's own.
    static let knownFields: [String] = [
        "title", "priority", "summary", "tags", "entities",
        "promoted_from", "governs", "source", "template", "seed", "locked", "stale",
        "invalidated_at", "invalidated_reason", "trashed_at", "trashed_reason"
    ]
    
    private static let priorities: Set<String> = ["eager", "lazy"]
    private static let fence = "---"
    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
    private static let lineFeed = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")
    
    private let form = FrontmatterValue()
    
    // MARK: - Initializer
    // MARK: - Public
    /// What a file says, whatever it holds. A line that is not of its form says nothing and is a fault.
    func read(_ data: Data) -> NoteReading {
        let encoded = lines(of: data)
        let lines = encoded.map { line in String(decoding: line, as: UTF8.self) }
        var faults: [Int: FrontmatterFault.Reason] = [:]
        var document = FrontmatterDocument()
        var bodyStart = 0
        
        if lines[0] == Self.fence {
            if let end = lines.dropFirst().firstIndex(of: Self.fence) {
                faults = read(lines[1 ..< end], into: &document)
                bodyStart = end + 1
            } else {
                faults[0] = .unclosed
            }
        }
        
        for (index, line) in encoded.enumerated() where faults[index] == nil && String(bytes: line, encoding: .utf8) == nil {
            faults[index] = .notUTF8
        }
        
        // The last line is what stands after the last line feed, so it is no empty line even when it is empty.
        while bodyStart < lines.count - 1, lines[bodyStart].isEmpty { bodyStart += 1 }
        
        return NoteReading(
            document: document,
            body: lines[min(bodyStart, lines.count)...].joined(separator: "\n"),
            faults: faults.sorted { lhs, rhs in lhs.key < rhs.key }
                .map { index, reason in FrontmatterFault(line: index + 1, reason: reason) }
        )
    }
    
    /// What a file says, for one who will write it again. A line that says nothing would be lost, so it is thrown.
    func parse(_ text: String) throws -> (FrontmatterDocument, String) {
        let reading = read(Data(text.utf8))
        
        if let fault = reading.faults.first { throw fault }
        
        return (reading.document, reading.body)
    }
    
    /// The front matter of a file that reads back as the document. Refuses a value that no line could hold.
    func dump(_ document: FrontmatterDocument) throws -> String {
        guard Self.priorities.contains(document.priority) else {
            throw FrontmatterError.unwritable(key: "priority", value: document.priority, expected: "eager or lazy")
        }
        
        var lines = [
            try line("title", document.title),
            try line("priority", document.priority),
            try line("tags", list: document.tags),
            try line("summary", document.summary)
        ]
        
        for (key, names) in [
            ("entities", document.entities ?? []),
            ("promoted_from", document.promotedFrom ?? []),
            ("governs", document.governs)
        ] where !names.isEmpty {
            lines.append(try line(key, list: names))
        }
        if !document.source.isEmpty { lines.append(try line("source", sources: document.source)) }
        if let template = document.template, !template.isEmpty { lines.append(try line("template", template)) }
        for (key, holds) in [("seed", document.seed), ("locked", document.locked), ("stale", document.stale)] where holds {
            lines.append("\(key): true")
        }
        if let time = document.invalidatedAt { lines.append("invalidated_at: \(time)") }
        if let reason = document.invalidatedReason, !reason.isEmpty {
            lines.append(try line("invalidated_reason", reason))
        }
        if let time = document.trashedAt { lines.append("trashed_at: \(time)") }
        if let reason = document.trashedReason, !reason.isEmpty { lines.append(try line("trashed_reason", reason)) }
        for (key, value) in document.extra.sorted(by: { lhs, rhs in lhs.key < rhs.key }) {
            lines.append(try line(key, value))
        }
        
        return ([Self.fence] + lines + [Self.fence, "", ""]).joined(separator: "\n")
    }
    
    /// The start of a reason on one line, as the front matter keeps it.
    func reasonLine(_ reason: String) -> String {
        String(
            String.UnicodeScalarView(
                reason.unicodeScalars.prefix(200).map { scalar in
                    FrontmatterValue.lineEnds.contains(scalar) ? " " : scalar
                }
            )
        )
    }
    
    /// The sources an operation gives, as one text or several.
    func decodeSource(_ raw: Any) throws -> [String] {
        let sources = raw as? [Any] ?? [raw]
        
        return try sources.map { element in
            guard let source = element as? String, !source.isEmpty else {
                throw FrontmatterError.unwritable(
                    key: "source",
                    value: "\(element)",
                    expected: "a text or a list of texts, none of them empty"
                )
            }
            
            return source
        }
    }
    
    // MARK: - Private
    /// The lines of a file, parted at each line feed, and at each carriage return with the line feed after it.
    private func lines(of data: Data) -> [[UInt8]] {
        var lines: [[UInt8]] = [[]]
        var previous: UInt8?
        
        for byte in data.dropFirst(data.starts(with: Self.byteOrderMark) ? Self.byteOrderMark.count : 0) {
            switch byte {
            case Self.lineFeed where previous == Self.carriageReturn: break
            case Self.lineFeed, Self.carriageReturn: lines.append([])
            default: lines[lines.count - 1].append(byte)
            }
            
            previous = byte
        }
        
        return lines
    }
    
    private func read(
        _ lines: ArraySlice<String>,
        into document: inout FrontmatterDocument
    ) -> [Int: FrontmatterFault.Reason] {
        var faults: [Int: FrontmatterFault.Reason] = [:]
        var last: [String: (index: Int, value: String)] = [:]
        
        for index in lines.indices {
            switch line(lines[index]) {
            case .blank:
                continue
            
            case .other:
                faults[index] = .noField
            
            case let .field(key, value):
                if let earlier = last.updateValue((index, value), forKey: key) {
                    faults[earlier.index] = .repeated(key: key)
                }
            }
        }
        
        for (key, field) in last where !field.value.isEmpty {
            if let reason = take(key, field.value, into: &document) { faults[field.index] = reason }
        }
        
        return faults
    }
    
    private func line(_ text: String) -> Line {
        guard let colon = text.unicodeScalars.firstIndex(of: ":") else {
            return form.trimmed(text).isEmpty ? .blank : .other
        }
        
        let key = String(text.unicodeScalars[..<colon])
        
        guard isKey(key) else { return .other }
        
        return .field(
            key: key,
            value: form.trimmed(String(text.unicodeScalars[text.unicodeScalars.index(after: colon)...]))
        )
    }
    
    private func isKey(_ text: String) -> Bool {
        guard let first = text.utf8.first, !(0x30...0x39).contains(first) else { return false }
        
        return text.utf8.allSatisfy { byte in
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"),
                UInt8(ascii: "A")...UInt8(ascii: "Z"),
                UInt8(ascii: "0")...UInt8(ascii: "9"),
                UInt8(ascii: "_"):
                true
            
            default:
                false
            }
        }
    }
    
    /// Puts what a field says into the document, or tells why it says nothing.
    private func take(
        _ key: String,
        _ value: String,
        into document: inout FrontmatterDocument
    ) -> FrontmatterFault.Reason? {
        switch key {
        case "id":
            return .address
        
        case "title":
            document.title = value
        
        case "summary":
            document.summary = value
        
        case "invalidated_reason":
            document.invalidatedReason = value
        
        case "trashed_reason":
            document.trashedReason = value
        
        case "priority":
            guard Self.priorities.contains(value) else {
                return .malformed(key: key, expected: "eager or lazy")
            }
            
            document.priority = value
        
        case "tags", "entities", "promoted_from":
            guard let names = form.list(value) else {
                return .malformed(key: key, expected: "a list in brackets, such as [a, b]")
            }
            
            switch key {
            case "tags": document.tags = names
            case "entities": document.entities = names.isEmpty ? nil : names
            default: document.promotedFrom = names.isEmpty ? nil : names
            }
        
        case "governs":
            guard let names = form.list(value), names.allSatisfy({ name in ActionName(name) != nil }) else {
                return .malformed(key: key, expected: "a list of action names in brackets, such as [create_note, commit]")
            }
            
            document.governs = names
        
        case "source":
            guard let sources = form.sources(value) else {
                return .malformed(key: key, expected: "one source, or a JSON array of texts such as [\"/a/b.swift\"]")
            }
            
            document.source = sources
        
        case "template":
            guard NoteAddress.isID(value) else { return .malformed(key: key, expected: "a note id") }
            
            document.template = value
        
        case "seed", "locked", "stale":
            guard let holds = form.bool(value) else { return .malformed(key: key, expected: "true or false") }
            
            switch key {
            case "seed": document.seed = holds
            case "locked": document.locked = holds
            default: document.stale = holds
            }
        
        case "invalidated_at", "trashed_at":
            guard let time = form.time(value) else {
                return .malformed(key: key, expected: "a whole number of seconds since 1970")
            }
            
            if key == "trashed_at" { document.trashedAt = time } else { document.invalidatedAt = time }
        
        default:
            document.extra[key] = value
        }
        
        return nil
    }
    
    private func line(_ key: String, _ value: String) throws -> String {
        guard form.isOneLine(value) else {
            throw FrontmatterError.unwritable(key: key, value: value, expected: "one line")
        }
        
        return "\(key): \(form.trimmed(value))"
    }
    
    private func line(_ key: String, list items: [String]) throws -> String {
        guard let names = form.names(items) else {
            throw FrontmatterError.unwritable(
                key: key,
                value: "\(items)",
                expected: "a list of names, each on one line, not empty and without a comma"
            )
        }
        
        return "\(key): [\(names.joined(separator: ", "))]"
    }
    
    private func line(_ key: String, sources: [String]) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        
        return "\(key): \(String(decoding: try encoder.encode(sources), as: UTF8.self))"
    }
}
