//
//  LintTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Lint Tests", .serialized)
struct LintTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("two sections on one path are an error, and the path is named")
    func collisionSurfacesAsError() throws {
        // Given
        create("tlint-broken", content: "## ok\nbody\n")
        
        try home.overwriteBody(of: "tlint-broken", with: "## A\nfoo\n## A\nbar\n")
        
        // When
        let collisions = try issues(of: "tlint-broken").filter { issue in issue.code == "path-collision" }
        
        // Then
        #expect(collisions.count == 1)
        #expect(collisions[0].severity == "error")
        #expect(collisions[0].message.contains("## A"))
    }
    
    @Test("a Korean note with a compound identifier is thin until an alias for it is active")
    func enrichThinFiresUntilAnAliasIsActive() throws {
        // Given
        create("harbor", content: "## 구조\nHarborLampKeeper 가 등불을 지킨다. harbor lamp\n")
        
        #expect(try issues(of: "harbor").contains { issue in issue.code == "enrich-thin" && issue.severity == "warn" })
        
        // When
        let result = home.apply([
            "op": "add_retrieval_terms", "id": "harbor", "kind": "alias", "terms": ["harbor lamp"]
        ])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(!(try codes(of: "harbor").contains("enrich-thin")))
    }
    
    @Test("a short word in Latin letters does not make a Korean note thin")
    func enrichThinSkipsShortWords() throws {
        // Given
        create("harbor", content: "## 구조\niLamp 등불의 동작.\n")
        
        // When
        
        // Then
        #expect(!(try codes(of: "harbor").contains("enrich-thin")))
    }
    
    @Test("a tag too short to measure is skipped rather than guessed at")
    func tagNearDuplicateSkipsShortTags() throws {
        // Given
        createTagged("ts-a", tags: ["ci"])
        createTagged("ts-b", tags: ["cli"])
        
        // When
        
        // Then
        #expect(!(try allIssues().contains { issue in
            issue.code == "tag-near-duplicate" && issue.message.contains("'ci'")
        }))
    }
    
    @Test("two tags that differ by a digit are enumerable, not near-duplicates")
    func tagNearDuplicateSkipsEnumerableTags() throws {
        // Given
        createTagged("ti-a", tags: ["lamp-303"])
        createTagged("ti-b", tags: ["lamp-353"])
        
        // When
        
        // Then
        #expect(!(try allIssues().contains { issue in issue.code == "tag-near-duplicate" }))
    }
    
    @Test("lint filters by code and severity, and a limit keeps the most severe finding")
    func lintFiltersByCodeSeverityLimit() throws {
        // Given
        create("a-warned", content: "## A\n#orchard\n")
        create("b-broken", content: "## A\nbody\n")
        
        try home.overwriteBody(of: "b-broken", with: "## A\nx\n## A\ny\n")
        
        // When
        
        // Then
        #expect(try Set(scan().map(\.severity)) == ["warn", "error"])
        #expect(try scan(severity: "error").map(\.code) == ["path-collision"])
        #expect(try scan(code: "bare-hash-line").map(\.target.subject) == ["a-warned"])
        #expect(try scan(limit: 1).map(\.severity) == ["error"])
    }
    
    @Test("an unclosed fence is an error, and the line it opened on is named")
    func fenceUnclosedIsError() throws {
        // Given
        create("tlint-fence", content: "## A\nok body\n")
        
        try home.overwriteBody(of: "tlint-fence", with: "## A\n```json\n{\"x\": 1}\n")
        
        // When
        let found = try issues(of: "tlint-fence").filter { issue in issue.code == "fence-unclosed" }
        
        // Then
        #expect(found.count == 1)
        #expect(found[0].severity == "error")
        #expect(found[0].message.contains("line 2"))
    }
    
    @Test("text inside a closed fence is code, so neither the fence nor the hash rule fires")
    func closedFenceWithHashInsideIsClean() throws {
        // Given
        create("tlint-fence2", content: "## A\n```sh\n#comment\n```\nbody text\n")
        
        // When
        
        // Then
        let found = try codes(of: "tlint-fence2")
        
        #expect(!found.contains("fence-unclosed"))
        #expect(!found.contains("bare-hash-line"))
    }
    
    @Test("a line that opens with a hash and no space is flagged")
    func bareHashLineIsFlagged() throws {
        // Given
        create("harbor", content: "## A\n#orchard in bloom\n")
        
        // When
        let found = try issues(of: "harbor").filter { issue in issue.code == "bare-hash-line" }
        
        // Then
        #expect(found.map(\.severity) == ["warn"])
    }
    
    @Test("a wikilink is reported by the id it names", arguments: ["orchard", "env.orchard"])
    func wikilinkIsReported(id: String) throws {
        // Given
        create("harbor", content: "## A\nsee [[\(id)]]\n")
        
        // When
        let found = try issues(of: "harbor").filter { issue in issue.code == "wikilink-style" }
        
        // Then
        #expect(found.count == 1)
        #expect(found.first?.message.contains("[[\(id)]]") == true)
    }
    
    @Test("a heading that skips a level is reported with the jump it made")
    func headingSkipFlagsLevelJump() throws {
        // Given
        create("tlint-skip", content: "## A\nbody one\n#### B\ndeep body\n")
        
        // When
        
        // Then
        #expect(try issues(of: "tlint-skip")
            .contains { issue in issue.code == "heading-skip" && issue.message.contains("h2→h4") })
    }
    
    @Test("a heading immediately followed by another suggests its content was displaced")
    func adjacentEmptyHeadingSignalsDisplacedContent() throws {
        // Given
        create("tlint-adj", content: "## A\n## B\nreal body here\n")
        create("tlint-adj2", content: "## A\n\n## B\nreal body here\n")
        
        // When
        let adjacent = try issues(of: "tlint-adj")
        let spaced = try issues(of: "tlint-adj2")
        
        // Then
        #expect(adjacent.contains { issue in
            issue.code == "adjacent-empty-heading" && issue.message.contains("## A")
        })
        #expect(!spaced.contains { issue in issue.code == "adjacent-empty-heading" },
            "a blank line between them is deliberate spacing, not displacement")
        #expect(spaced.contains { issue in issue.code == "empty-section" })
    }
    
    @Test("a declared source that is not on disk is reported with the path it named")
    func staleSourceFlagsMissingAbsolutePath() throws {
        // Given
        create("tlint-src", content: "## A\nbody text\n")
        
        home.apply([
            "op": "set_frontmatter", "id": "tlint-src",
            "fields": ["source": ["/nonexistent/harbor.txt"]]
        ])
        
        // When
        
        // Then
        #expect(try issues(of: "tlint-src")
            .contains { issue in issue.code == "stale-source" && issue.message.contains("/nonexistent/") })
    }
    
    @Test("a citation that misses an id by a branch, a letter or a cut is reported with the note it means", arguments: [
        ("`env.tone-exemplars`", "persona.tone-exemplars"),
        ("`tone-exemplars`", "persona.tone-exemplars"),
        ("[[tone-exemplars]]", "persona.tone-exemplars"),
        ("`persona.tone-exemplar`", "persona.tone-exemplars"),
        ("`persna.tone-exemplars`", "persona.tone-exemplars"),
        ("`tone-exemplar`", "persona.tone-exemplars"),
        ("`persona.tone-mimic`", "persona.tone-mimic-procedure"),
        ("`tone-mimic`", "persona.tone-mimic-procedure")
    ])
    func danglingNoteReferenceReadsAddresses(citation: String, meant: String) throws {
        // Given
        create("persona.tone-exemplars", content: "## A\nbody\n")
        create("persona.tone-mimic-procedure", content: "## A\nbody\n")
        create("env.cites", content: "## A\nsee \(citation) for detail.\n")
        
        // When
        let found = try issues(of: "env.cites").filter { issue in issue.code == "dangling-note-ref" }
        
        // Then
        #expect(found.count == 1)
        #expect(found.first?.message.hasSuffix("nearest id: \(meant)") == true, "\(found.map(\.message))")
    }
    
    @Test("a name of something else, and a note's own name, are no dangling references", arguments: [
        "`config.toml`", "`main.tone-exemplars`", "`links.half-life-days`", "`cites-itself`", "`tone`", "`lamp-post-id`"
    ])
    func danglingNoteReferenceLeavesOtherNames(citation: String) throws {
        // Given
        create("persona.tone-exemplars", content: "## A\nbody\n")
        create("persona.tone", content: "## A\nbody\n")
        create("skill.skill-cites-itself", content: "## A\nbody\n")
        create("env.cites-itself", content: "## A\nsee \(citation) for detail.\n")
        
        // When
        
        // Then
        #expect(!(try codes(of: "env.cites-itself").contains("dangling-note-ref")))
    }
    
    @Test("an id one edit away is nearer than a longer one, and the first of two such ids is named", arguments: [
        ("harbor-light", "harbor-ligh"),
        ("stone-wallx", "stone-walla")
    ])
    func danglingNoteReferencePrefersAnEdit(citation: String, meant: String) throws {
        // Given
        for id in ["harbor-ligh", "harbor-light-east", "stone-walla", "stone-wallb", "stone-wallx-north"] {
            create(id, content: "## A\nbody\n")
        }
        
        create("cites", content: "## A\nsee `\(citation)` for detail.\n")
        
        // When
        let found = try issues(of: "cites").filter { issue in issue.code == "dangling-note-ref" }
        
        // Then
        #expect(found.count == 1)
        #expect(found.first?.message.hasSuffix("nearest id: \(meant)") == true, "\(found.map(\.message))")
    }
    
    @Test("a citation that two longer ids begin with is not guessed at")
    func danglingNoteReferenceDoesNotGuess() throws {
        // Given
        create("lamp-post-east", content: "## A\nbody\n")
        create("lamp-post-west", content: "## A\nbody\n")
        create("cites", content: "## A\nsee `lamp-post` for detail.\n")
        
        // When
        
        // Then
        #expect(!(try codes(of: "cites").contains("dangling-note-ref")))
    }
    
    @Test("the catalog's warnings and the dismissal gate come from the same registration")
    func catalogAndDismissGateAgree() {
        // Given
        
        // When
        let catalogWarns = Set(
            home.lintScanner.ruleCatalog().filter { rule in rule.severity == "warn" }.map(\.code)
        )
        
        // Then
        #expect(catalogWarns == home.lintScanner.dismissibleCodes,
            "the catalog advertises a warning the dismissal gate does not accept, or the reverse")
    }
    
    @Test("a tag written by its alias in a file is reported with the canonical name")
    func tagAliasViolationFlagsFrontmatterDrift() throws {
        // Given
        createTagged("harbor", tags: ["lamp"])
        home.apply(["op": "rename_tag", "from_tag": "lamp", "to_tag": "lantern", "add_alias": true])
        
        #expect(!(try codes(of: "harbor").contains("tag-alias-violation")))
        
        // When
        try home.bodyText(of: "harbor")
            .replacingOccurrences(of: "lantern", with: "lamp")
            .write(to: home.indexedPath(of: "harbor"), atomically: true, encoding: .utf8)
        
        // Then
        let found = try issues(of: "harbor").filter { issue in issue.code == "tag-alias-violation" }
        
        #expect(found.count == 1)
        #expect(found.first?.message.contains("lantern") == true)
    }
    
    @Test("a note with nothing to be found by is isolated until it is linked, even to a stale note")
    func isolationEndsWithALink() throws {
        // Given
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        
        #expect(try scan(code: "isolated").map(\.target.subject) == ["harbor", "orchard"])
        
        // When
        try home.linkNotes("harbor", "orchard", kind: "cooccur")
        
        // Then
        #expect(try scan(code: "isolated").isEmpty)
        
        // When
        #expect(home.apply(["op": "invalidate", "id": "orchard", "reason": "test"]).status == "ok")
        
        // Then
        #expect(!(try scan(code: "isolated").map(\.target.subject).contains("harbor")))
    }
    
    // MARK: - Public
    // MARK: - Private
    @discardableResult
    private func create(_ id: String, content: String, tag: String = "tech") -> OperationsResult {
        home.createNote(id: id, tags: [tag, "test"], content: content)
    }
    
    @discardableResult
    private func createTagged(_ id: String, tags: [String]) -> OperationsResult {
        home.createNote(id: id, tags: ["tech"] + tags, content: "## A\nx body\n")
    }
    
    private func issues(of noteId: String) throws -> [LintIssue] {
        try home.readScope { db in try home.lintScanner.lintNote(db, nid: noteId) }
    }
    
    private func codes(of noteId: String) throws -> Set<String> {
        Set(try issues(of: noteId).map(\.code))
    }
    
    private func allIssues() throws -> [LintIssue] {
        try home.readScope { db in try home.lintScanner.lintAll(db) }
    }
    
    private func scan(code: String? = nil, severity: String? = nil, limit: Int? = nil) throws -> [LintIssue] {
        try home.readScope { db in
            try home.lintScanner.scan(
                db,
                id: nil,
                code: code,
                severity: severity,
                limit: limit,
                includeDismissed: false
            )
        }
    }
}
