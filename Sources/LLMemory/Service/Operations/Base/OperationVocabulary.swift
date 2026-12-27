//
//  OperationVocabulary.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// The closed vocabularies of the op language: the values an op may name, as opposed to the free text it may carry.
public enum OperationVocabulary {
    public static let tagRegex = try! NSRegularExpression(pattern: #"^[a-z0-9][a-z0-9-]*$"#)
    public static let headingMarkerRegex = try! NSRegularExpression(
        pattern: #"^(#{1,6})\s+(.+?)\s*$"#,
        options: [.dotMatchesLineSeparators]
    )
    
    public static let validPriority: Set<String> = ["eager", "lazy"]
    public static let flagKinds: Set<String> = ["reconsolidate", "stale_ref"]
    public static let validPatchActions: Set<String> = ["replace", "append", "prepend", "remove"]
    // Frontmatter is the source of truth for a note's knowledge, so `set_frontmatter` accepts unknown keys into `extra`
    // (`note_extra`). Ops may not author the keys below: identity, lifecycle state owned by other ops, or human-only
    // fields. `seed` marks a planted copy that the next release overwrites, so a note must not be able to grant itself
    // that.
    public static let frontmatterReserved: Set<String> = [
        "id", "template", "seed", "locked",
        "stale", "invalidated_at", "invalidated_reason",
        "trashed_at", "trashed_reason"
    ]
    public static let extraKeyRegex = try! NSRegularExpression(pattern: #"^[A-Za-z_][A-Za-z0-9_]*\z"#)
}
