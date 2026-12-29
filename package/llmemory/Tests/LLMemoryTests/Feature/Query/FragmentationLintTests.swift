//
//  FragmentationLintTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("FragmentationLint Tests", .serialized)
struct FragmentationLintTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the message about an oversized note names the command that reads it in parts")
    func oversizedNamesTheNextCommand() throws {
        // Given
        create("harbor", content: "## A\n" + String(repeating: "word ", count: 2_500) + "\n")
        
        try home.write { database in
            try ReadingLedger(home.brain).add(StoreTransaction(database), "harbor", words: 2_500, at: home.now)
        }
        
        // When
        let issues = try lint(code: "note-oversized")
        
        // Then
        #expect(issues.count == 1)
        #expect(issues.first?.message.contains("query get harbor --toc") == true)
    }
    
    @Test("a note grows without bound from eight dated sections on, however short they are")
    func growthFiresOnDatedSections() throws {
        // Given
        create("seven", content: Self.datedSections(count: 7))
        create("eight", content: Self.datedSections(count: 8))
        
        // When
        
        // Then
        #expect(try subjects(of: "growth-unbounded") == ["eight"])
    }
    
    @Test("a note whose id already carries its period is a sealed bucket, not a live buffer")
    func growthSkipsAlreadyRolledPeriodNotes() throws {
        // Given
        for noteId in ["frag-log-260701", "frag-log-260701-06", "frag-log-260701-06-am"] {
            #expect(create(noteId, content: Self.datedSections(count: 12)).status == "ok")
        }
        
        // When
        
        // Then
        #expect(try subjects(of: "growth-unbounded").isEmpty,
            "a period-stamped id is a rolled bucket, not a live buffer")
    }
    
    @Test("a date inside a section title is a topic, not a log entry")
    func growthIgnoresTopicalSections() throws {
        // Given
        let body = (1 ... 10).map { index in "## Background \(index) (decided 2026-07-01)\nprose\n" }.joined()
        
        #expect(create("frag-topics", content: body).status == "ok")
        
        // When
        
        // Then
        #expect(try subjects(of: "growth-unbounded").isEmpty)
    }
    
    @Test("an unlinked family is reported once for the family, not once per member")
    func fragmentUnlinkedFiresOncePerFamily() throws {
        // Given
        #expect(create("harbor-run", content: "## Index\nthe list of runs\n").status == "ok")
        
        for suffix in ["alpha", "beta", "gamma", "delta"] {
            #expect(create("harbor-run-\(suffix)", content: "## A\nbody\n").status == "ok")
        }
        
        // When
        let issues = try lint(code: "fragment-unlinked")
        
        // Then
        #expect(issues.count == 1, "expected one family finding, got \(issues.map(\.target.subject))")
        #expect(issues[0].message.contains("harbor-run"))
        #expect(issues[0].message.contains("4/4"))
        #expect(try subjects(of: "gist-missing").isEmpty, "a family with a gist does not need one")
    }
    
    @Test("members that cite each other are reachable, so only the missing gist is reported")
    func fragmentSatisfiedByDeliberateSiblingLink() throws {
        // Given
        #expect(create("harbor-run-alpha", content: "## A\nsee `harbor-run-beta`\n").status == "ok")
        #expect(create("harbor-run-beta", content: "## A\nsee `harbor-run-alpha`\n").status == "ok")
        #expect(create("harbor-run-gamma", content: "## A\nsee `harbor-run-alpha`\n").status == "ok")
        
        // When
        
        // Then
        #expect(try subjects(of: "fragment-unlinked").isEmpty, "members that cite each other are reachable")
        #expect(try subjects(of: "gist-missing").count == 1,
            "a missing gist is a different failure from being isolated")
    }
    
    @Test("a note that cites every member is the index, whatever its name and branch")
    func noteCitingEveryMemberIsTheIndex() throws {
        // Given
        for suffix in ["alpha", "beta", "gamma"] {
            create("log.harbor-run-\(suffix)", content: "## A\nbody\n")
        }
        
        #expect(try subjects(of: "gist-missing") == ["log.harbor-run-alpha"])
        #expect(try subjects(of: "fragment-unlinked") == ["log.harbor-run-alpha"])
        
        // When
        create("harbor", content: """
            ## Runs
            `log.harbor-run-alpha`, `log.harbor-run-beta` and `log.harbor-run-gamma`
            
            """)
        
        // Then
        #expect(try subjects(of: "gist-missing").isEmpty)
        #expect(try subjects(of: "fragment-unlinked").isEmpty)
    }
    
    @Test("a note that cites only some of the members is no index")
    func noteCitingSomeMembersIsNoIndex() throws {
        // Given
        for suffix in ["alpha", "beta", "gamma"] {
            create("harbor-run-\(suffix)", content: "## A\nbody\n")
        }
        
        // When
        create("harbor", content: "## Runs\n`harbor-run-alpha` and `harbor-run-beta`\n")
        
        // Then
        #expect(try subjects(of: "gist-missing") == ["harbor-run-alpha"])
        #expect(try lint(code: "fragment-unlinked").first?.message.contains("3/3") == true)
    }
    
    @Test("a member that cites all the others is the index of the family")
    func memberCitingTheOthersIsTheIndex() throws {
        // Given
        create("pair-src", content: "## A\nalpha\n## B\nbeta, see `pair-src-one`\n")
        
        // When
        let result = split(from: "pair-src", into: [("pair-src-one", "## A"), ("pair-src-two", "## B")])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try subjects(of: "gist-missing").isEmpty)
    }
    
    @Test("notes named by a date are a series, not the parts of one text", arguments: [
        ["260701", "260702", "260703"], ["20260701", "20260702", "20260703"], ["2607", "2608", "2609"]
    ])
    func datedNotesAreNoFamily(dates: [String]) throws {
        // Given
        for date in dates { create("harbor-log-\(date)", content: "## A\nbody\n") }
        
        // When
        
        // Then
        #expect(try subjects(of: "gist-missing").isEmpty)
        #expect(try subjects(of: "fragment-unlinked").isEmpty)
    }
    
    @Test("notes numbered in order are the parts of one text")
    func numberedNotesAreAFamily() throws {
        // Given
        for number in 1 ... 3 { create("harbor-tale-\(number)", content: "## A\nbody\n") }
        
        // When
        
        // Then
        #expect(try subjects(of: "gist-missing") == ["harbor-tale-1"])
    }
    
    @Test("a name prefix shared across branches is coincidence, not a family")
    func fragmentIgnoresCrossBranchPrefixCoincidence() throws {
        // Given
        #expect(create("tech.shared-name-one", content: "## A\nb\n").status == "ok")
        #expect(create("flow.shared-name-two", content: "## A\nb\n").status == "ok")
        #expect(create("persona.shared-name-three", content: "## A\nb\n").status == "ok")
        
        // When
        
        // Then
        #expect(try subjects(of: "fragment-unlinked").isEmpty)
    }
    
    @Test("a stem of one word makes no family")
    func fragmentIgnoresSingleSegmentStem() throws {
        // Given
        for suffix in ["one", "two", "three"] { create("harbor-\(suffix)", content: "## A\nb\n") }
        
        // When
        
        // Then
        #expect(try subjects(of: "fragment-unlinked").isEmpty)
    }
    
    @Test("a clique is one family: a longer shared prefix must not split it into a phantom sub-family")
    func siblingCliqueSuppressesPrefixSubFamily() throws {
        // Given
        #expect(create("harbor-x", content: "## Map\nindex\n").status == "ok")
        #expect(create("harbor-x-src", content: "## A\na\n## B\nb\n## C\nc\n## D\nd\n## E\ne\n").status == "ok")
        
        let names = ["core", "walkway-exec", "walkway-resolve", "walkway-validate", "misc"]
        let sections = ["## A", "## B", "## C", "## D", "## E"]
        
        // When
        let result = split(from: "harbor-x-src", into: zip(names, sections).map { name, section in
            ("harbor-x-\(name)", section)
        })
        
        // Then
        let gists = try lint(code: "gist-missing")
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(!gists.contains { issue in issue.message.contains("harbor-x-walkway") },
            "clique members were re-grouped by a longer shared prefix: \(gists.map(\.message))")
    }
    
    @Test("a note that joins a clique's family by name but not by edge is judged and named")
    func unlinkedEpisodeBesideCliqueIsAbsorbedAndReported() throws {
        // Given
        #expect(create("harbor-y-src", content: "## A\na\n## B\nb\n## C\nc\n").status == "ok")
        
        let result = split(from: "harbor-y-src", into: [
            ("harbor-y-a", "## A"), ("harbor-y-b", "## B"), ("harbor-y-c", "## C")
        ])
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(create("harbor-y-history", content: "## A\nno links here\n").status == "ok")
        
        // When
        let issues = try lint(code: "fragment-unlinked")
        
        // Then
        #expect(issues.count == 1, "the absorbed member must be judged: \(issues.map(\.message))")
        #expect(issues[0].message.contains("1/4"), "the notes of the split are linked: \(issues[0].message)")
        #expect(issues[0].message.contains("harbor-y-history"), "the unlinked member must be named")
    }
    
    @Test("two notes of one split are a family, and still are after a rebuild")
    func twoNotesOfOneSplitAreAFamily() throws {
        // Given
        create("pair-src", content: "## A\nalpha\n## B\nbeta\n")
        
        let result = split(from: "pair-src", into: [("pair-src-one", "## A"), ("pair-src-two", "## B")])
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(try subjects(of: "gist-missing") == ["pair-src-one"])
        
        // When
        _ = try indexer.buildLocked(home.connection(), home.brain, rebuild: true)
        
        // Then
        #expect(try subjects(of: "gist-missing") == ["pair-src-one"])
    }
    
    @Test("a link that is no lineage is not recorded as one")
    func linkLineageRefusesAnAssociation() throws {
        // Given
        create("harbor", content: "## A\nboats\n")
        create("orchard", content: "## A\ntrees\n")
        
        // When
        let result = home.apply(["op": "link_lineage", "src": "harbor", "dst": "orchard", "kind": "assoc"])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("invalid lineage kind"), "\(result.error)")
    }
    
    @Test("the gist warning closes once an index note exists")
    func gistMissingClosesWhenIndexNoteExists() throws {
        // Given
        for suffix in ["one", "two", "three"] {
            #expect(create("harbor-pass-\(suffix)", content: "## A\nb\n").status == "ok")
        }
        
        #expect(try subjects(of: "gist-missing") == ["harbor-pass-one"])
        
        // When
        #expect(create("harbor-pass", content: "## Index\n- one\n- two\n- three\n").status == "ok")
        
        // Then
        #expect(try subjects(of: "gist-missing").isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func datedSections(count: Int) -> String {
        (1 ... count)
            .map { day in "## 2026-07-\(String(format: "%02d", day))\nentry\n" }
            .joined()
    }
    
    @discardableResult
    private func create(_ id: String, content: String, tag: String = "tech") -> OperationsResult {
        home.createNote(id: id, tags: [tag, "frag"], content: content)
    }
    
    @discardableResult
    private func split(from source: String, into children: [(id: String, section: String)]) -> OperationsResult {
        home.apply([
            "op": "split_note",
            "from_id": source,
            "into": children.map { child in
                [
                    "id": child.id, "title": child.id, "tags": ["tech"],
                    "summary": "summary", "sections": [child.section]
                ] as [String: Any]
            }
        ])
    }
    
    private func lint(code: String) throws -> [LintIssue] {
        try home.readScope { db in
            try home.lintScanner.scan(db, id: nil, code: code, severity: nil, limit: nil, includeDismissed: false)
        }
    }
    
    private func subjects(of code: String) throws -> [String] {
        try lint(code: code).map(\.target.subject)
    }
}
