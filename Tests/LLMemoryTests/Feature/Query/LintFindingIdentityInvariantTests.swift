//
//  LintFindingIdentityInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

@testable import LLMemory
import Testing

@Suite("LintFindingIdentityInvariant Tests", .serialized)
struct LintFindingIdentityInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("no two findings from the document rules share one identity")
    func repeatedSubjectsDoNotCollideAcrossDocumentRules() {
        // Given
        
        // When
        let outputs = Self.findings(in: Self.repeatingBody)
        
        // Then
        var seen: [String: String] = [:]
        
        for output in outputs {
            let identity = "\(output.target.storageKey)\u{0}\(output.code)\u{0}\(output.key ?? "<nil>")"
            
            #expect(seen[identity] == nil, """
                two \(output.code) findings share one identity (key \(output.key ?? "<nil>")): \
                '\(seen[identity] ?? "")' and '\(output.message)'
                """)
            
            seen[identity] = output.message
        }
        
        let codes = Set(outputs.map(\.code))
        
        #expect(codes.contains("bare-hash-line"), "the probe body no longer trips bare-hash-line")
        #expect(codes.contains("wikilink-style"), "the probe body no longer trips wikilink-style")
    }
    
    @Test("repeated occurrences fold into one finding that still names the lines it folded")
    func collapsedFindingStillNamesEveryOccurrence() {
        // Given
        
        // When
        let outputs = Self.findings(in: Self.repeatingBody)
        
        // Then
        let hashFindings = outputs.filter { output in output.code == "bare-hash-line" }
        let wikiFindings = outputs.filter { output in output.code == "wikilink-style" }
        
        #expect(hashFindings.count == 2, "expected one finding per distinct line text")
        #expect(hashFindings.filter { finding in finding.message.contains("+1 more at line") }.count == 1,
            "the repeated line did not fold, or folded without naming its other occurrence")
        #expect(wikiFindings.count == 2, "expected one finding per distinct id")
        #expect(wikiFindings.filter { finding in finding.message.contains("+1 more at line") }.count == 1,
            "the repeated id did not fold, or folded without naming its other occurrence")
    }
    
    @Test("two sections with the same title under different parents stay distinct findings", arguments: [
        "heading-skip", "empty-section"
    ])
    func sameTitledSectionsUnderDifferentParentsStayDistinct(code: String) {
        // Given
        let body = "# Harbor\n### Detail\n\n# Orchard\n### Detail\n"
        
        // When
        let keys = Self.findings(in: body).filter { output in output.code == code }.map(\.key)
        
        // Then
        #expect(keys.count == 2)
        #expect(Set(keys).count == 2, "\(keys)")
    }
    
    @Test("a corpus rule whose findings share one identity is reported as an error")
    func collidingCorpusRuleIsAnError() throws {
        // Given
        let sut = LintScanner(rules: LintRuleRegistry(corpusDBRules: [CollidingCorpusRule()]), brain: home.brain)
        
        // When
        let issues = try home.readScope { db in try sut.lintAll(db) }
        
        // Then
        #expect(issues.contains { issue in issue.code == "lint-rule-identity-collision" && issue.severity == "error" })
    }
    
    @Test("two mistyped fields on one note are two findings")
    func twoMistypedFieldsAreTwoFindings() throws {
        // Given
        home.createNote(id: "harbor", fields: ["priorty": "x", "sumary": "y"])
        
        // When
        let codes = try home.readScope { db in try home.lintScanner.lintAll(db) }.map(\.code)
        
        // Then
        #expect(codes.filter { code in code == "field-typo" }.count == 2)
        #expect(!codes.contains("lint-rule-identity-collision"))
    }
    
    @Test("a note subject and a corpus subject spelled the same are still two subjects")
    func noteAndCorpusSubjectsWithTheSameSpellingDoNotCollide() {
        // Given
        let noteIssue = LintIssue("warn", "isolated", "n", .note("alpha"), key: nil)
        let corpusIssue = LintIssue("warn", "isolated", "c", .corpus("alpha"), key: nil)
        
        // When
        
        // Then
        #expect(home.lintScanner.checked([noteIssue, corpusIssue]).count == 2)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Each construct is there twice, so that its findings could collide.
    private static let repeatingBody = """
    # Harbor
    #boats come in
    the body points at [[some-note]], then points at [[some-note]] again.
    #boats come in
    #lamps go on
    and [[other-note]] appears once.
    
    ## List
    ### Detail
    
    ## List
    ### Detail
    
    """
    
    private static func findings(in body: String) -> [LintOutput] {
        LintEngine().run(LintRuleRegistry().documentRules, over: LintRuleRegistry().document(nid: "harbor", body: body))
    }
}
