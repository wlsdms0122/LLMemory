//
//  NoteAddress.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// The grammar of a note id: labels joined by dots. Nothing here needs to know where a brain's files are, so code that
/// does need a brain root belongs elsewhere.
public enum NoteAddress {
    // MARK: - Property
    /// An id is labels joined by dots, and the dots are directory separators.
    private static let idRegex = try! NSRegularExpression(
        pattern: #"^[a-z0-9][a-z0-9-]*(\.[a-z0-9][a-z0-9-]*)*\z"#
    )
    
    // MARK: - Initializer
    // MARK: - Public
    static func isID(_ text: String) -> Bool {
        idRegex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
    }
    
    /// One definition of what a prefix is, because three quietly different
    /// ones is how two fields of the same response come to disagree.
    static func labels(of id: String) -> [String] {
        id.split(separator: ".").map(String.init)
    }
    
    /// The path is relative to the brain root, so no root is needed to build it. Making it absolute is the job of
    /// `BrainLayout`.
    public static func relativeFile(forId id: String) -> String {
        "cortex/" + labels(of: id).joined(separator: "/") + ".md"
    }
    
    static func lastLabel(of id: String) -> Substring {
        guard let dot = id.utf8.lastIndex(of: UInt8(ascii: ".")) else { return id[...] }
        
        return id[id.utf8.index(after: dot)...]
    }
    
    /// The ancestor of `id` that is `depth` labels long, or nil if the id is
    /// shorter than that. `branch(of: "a.b.c", depth: 1)` is "a".
    static func branch(of id: String, depth: Int) -> String? {
        let labels = labels(of: id)
        
        guard labels.count >= depth, depth > 0 else { return nil }
        
        return labels.prefix(depth).joined(separator: ".")
    }
    
    /// An id equal to `prefix` counts as within it. Aggregation over a branch relies on this: a note at `a.b` is as
    /// much a member of `a.b` as `a.b.c` is. The appended dot keeps `a.bc` out.
    static func id(_ id: String, isWithin prefix: String) -> Bool {
        id == prefix || id.hasPrefix(prefix + ".")
    }
    
    /// A SQL expression for the first label of the id in `column`. It is an expression so that SQLite can do the
    /// aggregation. The hit log only grows, so its rows should not be pulled into Swift to be grouped.
    static func branchSQL(column: String, depth: Int = 1) -> String {
        precondition(depth == 1, "only the first label has a SQL spelling today")
        
        return """
            CASE WHEN instr(\(column), '.') > 0
                 THEN substr(\(column), 1, instr(\(column), '.') - 1)
                 ELSE \(column) END
            """
    }
    
    // MARK: - Private
}
