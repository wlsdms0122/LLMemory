//
//  QueryCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing

@Suite("QueryCommand Tests", .serialized)
struct QueryCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-query", seed: false)
    }
    
    // MARK: - Test
    @Test("a query of several words finds what holds any of them, each with its summary")
    func searchFindsAnyOfTheWords() {
        // Given
        
        // When
        let result = brain.run(["query", "search", "rope apple", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(Set(result.ids()) == ["harbor.pier", "orchard.apple"])
        #expect(result.rows().allSatisfy { row in (row["summary"] as? String)?.isEmpty == false })
    }
    
    @Test("--raw hands the operators of FTS5 through")
    func rawSearchKeepsOperators() {
        // Given
        
        // When
        let result = brain.run(["query", "search", "lamp NOT rope", "--raw", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids() == ["harbor.lighthouse"])
    }
    
    @Test("--tag leaves out a match without the tag")
    func searchKeepsToTheTag() {
        // Given
        
        // When
        let all = brain.run(["query", "search", "lamp", "--json"])
        let tagged = brain.run(["query", "search", "lamp", "--tag", "mooring", "--json"])
        
        // Then
        #expect(Set(all.ids()) == ["harbor.lighthouse", "harbor.pier"])
        #expect(tagged.ids() == ["harbor.pier"])
    }
    
    @Test("an answer that says the same is the same text")
    func sameAnswerIsTheSameText() {
        // Given
        let arguments = ["query", "get", "harbor.lighthouse", "--verbose", "--json", "--no-record"]
        
        // When
        let answers = (1...3).map { _ in brain.run(arguments).standardOutput }
        
        // Then
        #expect(answers[0].contains("harbor.lighthouse"))
        #expect(Set(answers).count == 1)
    }
    
    @Test("get gives the body and the core stats, and the times only with --verbose")
    func getGivesTheBodyAndTheStats() throws {
        // Given
        
        // When
        let core = brain.run(["query", "get", "harbor.lighthouse", "--json"])
        let verbose = brain.run(["query", "get", "harbor.lighthouse", "--verbose", "--json"])
        
        // Then
        let row = try #require(core.jsonArray()?.first)
        let stats = try #require(row["stats"] as? [String: Any])
        let verboseStats = try #require(verbose.jsonArray()?.first?["stats"] as? [String: Any])
        
        #expect(row["id"] as? String == "harbor.lighthouse")
        #expect((row["body"] as? String)?.contains("The keeper lights the lamp at dusk.") == true)
        #expect(stats["hit_count"] != nil)
        #expect(stats["created_at"] == nil)
        #expect(verboseStats["created_at"] != nil)
        #expect(verboseStats["edited_at"] != nil)
    }
    
    @Test("get gives the notes there are, and names an id there is none of")
    func getNamesAnUnknownId() {
        // Given
        
        // When
        let known = brain.run(["query", "get", "harbor.pier", "orchard.apple", "--json"])
        let mixed = brain.run(["query", "get", "harbor.pier", "no-such-note", "--json"])
        
        // Then
        #expect(known.succeeded, "\(known.standardError)")
        #expect(known.ids() == ["harbor.pier", "orchard.apple"])
        #expect(mixed.exitCode == 1)
        #expect(mixed.ids() == ["harbor.pier"])
        #expect(mixed.standardError.contains("no-such-note"))
    }
    
    @Test("get takes several ids given as one argument, as a shell that does not split a variable gives them")
    func getTakesIdsInOneArgument() {
        // Given
        
        // When
        let together = brain.run(["query", "get", "harbor.pier  orchard.apple\nharbor.lighthouse", "--json"])
        let part = brain.run(["query", "get", "harbor.pier orchard.apple", "--section", "## A"])
        
        // Then
        #expect(together.succeeded, "\(together.standardError)")
        #expect(together.ids() == ["harbor.pier", "orchard.apple", "harbor.lighthouse"])
        #expect(part.exitCode == 64)
        #expect(part.standardError.contains("pass a single id"))
    }
    
    @Test("--toc gives the contents of every note it is asked for, and names those there are not")
    func contentsOfSeveralNotes() {
        // Given
        
        // When
        let both = brain.run(["query", "get", "harbor.pier", "orchard.apple", "--toc", "--json"])
        let mixed = brain.run(["query", "get", "no-such-note", "harbor.pier", "--toc", "--json"])
        
        // Then
        #expect(both.succeeded, "\(both.standardError)")
        #expect(both.ids() == ["harbor.pier", "orchard.apple"])
        #expect(mixed.exitCode == 1)
        #expect(mixed.ids() == ["harbor.pier"])
        #expect(mixed.standardError.contains("no-such-note"))
    }
    
    @Test("list --priority gives the notes of that priority")
    func listKeepsToThePriority() {
        // Given
        set("priority", to: "eager", of: "orchard.apple")
        
        // When
        let result = brain.run(["query", "list", "--priority", "eager", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids() == ["orchard.apple"])
    }
    
    @Test("list --tag gives the notes with that tag")
    func listKeepsToTheTag() {
        // Given
        
        // When
        let result = brain.run(["query", "list", "--tag", "harbor", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(Set(result.ids()) == ["harbor.lighthouse", "harbor.pier"])
    }
    
    @Test("--verbose adds fields, in JSON as in the table")
    func listLevelIsApartFromFormat() throws {
        // Given
        
        // When
        let core = brain.run(["query", "list", "--json"])
        let verbose = brain.run(["query", "list", "--verbose", "--json"])
        let coreTable = brain.run(["query", "list"])
        let verboseTable = brain.run(["query", "list", "--verbose"])
        
        // Then
        let coreRow = try #require(core.jsonArray()?.first)
        let verboseRow = try #require(verbose.jsonArray()?.first)
        let coreHeader = try #require(coreTable.standardOutput.split(separator: "\n").first)
        let verboseHeader = try #require(verboseTable.standardOutput.split(separator: "\n").first)
        
        #expect(coreRow["summary"] != nil)
        #expect(coreRow["priority"] == nil && coreRow["created_at"] == nil)
        #expect(verboseRow["priority"] != nil && verboseRow["created_at"] != nil && verboseRow["edited_at"] != nil)
        #expect(coreHeader.contains("summary") && !coreHeader.contains("priority"))
        #expect(verboseHeader.contains("priority") && verboseHeader.contains("created"))
        #expect(coreTable.standardOutput.contains("where the boats are tied"))
    }
    
    @Test("a listing read as text is a note to a line, with nothing to fill it out")
    func listingIsANoteToALine() {
        // Given
        
        // When
        let result = brain.run(["query", "search", "lamp", "--tag", "mooring"])
        
        // Then
        #expect(result.standardOutput == """
            id | title | section | summary
            harbor.pier | Pier | ## Rope | where the boats are tied
            
            """)
    }
    
    @Test("--field finds a custom field by its key, and by its key and value")
    func listKeepsToACustomField() {
        // Given
        set("season", to: "autumn", of: "orchard.apple")
        
        // When
        let byKey = brain.run(["query", "list", "--field", "season", "--json"])
        let byValue = brain.run(["query", "list", "--field", "season=autumn", "--json"])
        let byOtherValue = brain.run(["query", "list", "--field", "season=spring", "--json"])
        
        // Then
        #expect(byKey.ids() == ["orchard.apple"])
        #expect(byValue.ids() == ["orchard.apple"])
        #expect(byOtherValue.succeeded, "\(byOtherValue.standardError)")
        #expect(byOtherValue.ids().isEmpty)
    }
    
    @Test("stats counts the notes, all of them or those of one branch")
    func statsCountsTheNotes() {
        // Given
        
        // When
        let all = brain.run(["query", "stats", "--json"])
        let branch = brain.run(["query", "stats", "--prefix", "harbor", "--json"])
        
        // Then
        #expect(all.jsonObject()?["total"] as? Int == 3, "\(all.standardError)")
        #expect(branch.jsonObject()?["total"] as? Int == 2, "\(branch.standardError)")
    }
    
    @Test("structure and tree give one level of the ids, with the notes below each", arguments: ["structure", "tree"])
    func givesOneLevelOfTheIds(command: String) {
        // Given
        
        // When
        let top = brain.run(["query", command, "--json"])
        let branch = brain.run(["query", command, "--prefix", "harbor", "--json"])
        
        // Then
        #expect(counts(top) == ["harbor": 2, "orchard": 1], "\(top.standardError)")
        #expect(counts(branch) == ["harbor.lighthouse": 1, "harbor.pier": 1], "\(branch.standardError)")
    }
    
    @Test("entity gives the notes that name it, and every entity when none is asked for")
    func entityGivesTheNotesThatNameIt() {
        // Given
        
        // When
        let named = brain.run(["query", "entity", "Keeper", "--json"])
        let all = brain.run(["query", "entity", "--json"])
        
        // Then
        let rows = named.jsonArray() ?? []
        
        #expect(Set(rows.compactMap { row in row["note_id"] as? String }) == ["harbor.lighthouse", "harbor.pier"])
        #expect(rows.allSatisfy { row in (row["summary"] as? String)?.isEmpty == false })
        #expect(Set((all.jsonArray() ?? []).compactMap { row in row["entity"] as? String }) == ["Keeper"])
    }
    
    @Test("neighbors gives the notes near one, and with --verbose what makes them near")
    func neighborsGivesTheNotesNearOne() throws {
        // Given
        #expect(brain.run(["query", "get", "harbor.lighthouse", "harbor.pier", "--session-id", "s"]).succeeded)
        #expect(brain.run(["query", "get", "harbor.lighthouse", "harbor.pier", "--session-id", "t"]).succeeded)
        
        // When
        let result = brain.run(["query", "neighbors", "--id", "harbor.lighthouse", "--verbose", "--json"])
        
        // Then
        let row = try #require(result.jsonArray()?.first)
        
        #expect(result.ids() == ["harbor.pier"])
        #expect(row["summary"] as? String == "where the boats are tied")
        #expect(row["entity"] as? Double ?? 0 > 0)
        #expect(row["fts"] as? Double ?? 0 > 0)
        #expect(row["link"] != nil)
    }
    
    @Test("neighbors refuses a number that is not whole or is less than none", arguments: ["-1", "2.5"])
    func neighborsRefuseACountOfAnotherForm(count: String) {
        // Given
        
        // When
        let result = brain.run(["query", "neighbors", "--id", "harbor.pier", "--k=\(count)", "--json"])
        
        // Then
        #expect(!result.succeeded)
        #expect(result.standardError.contains(count))
    }
    
    @Test("related gives the tags the brain has most of only with --verbose, in JSON as in the table")
    func relatedGivesTheTopTagsWithVerbose() {
        // Given
        let query = ["query", "related", "--input", #"{"text":"what hangs by the rope"}"#]
        
        // When
        let plain = brain.run(query + ["--json"])
        let plainTable = brain.run(query)
        let verbose = brain.run(query + ["--verbose", "--json"])
        let verboseTable = brain.run(query + ["--verbose"])
        
        // Then
        let topTags = verbose.jsonObject()?["top_tags"] as? [[Any]] ?? []
        
        #expect(plain.succeeded && plain.jsonObject()?["top_tags"] == nil, "\(plain.standardError)")
        #expect(plainTable.succeeded && !plainTable.standardOutput.contains("top tags"))
        #expect(topTags.contains { tag in tag.first as? String == "mooring" })
        #expect(verboseTable.standardOutput.contains("top tags"))
    }
    
    @Test("related gives the notes that hold the words of a text")
    func relatedGivesTheNotesATextBringsToMind() {
        // Given
        
        // When
        let result = brain.run(["query", "related", "--input", #"{"text":"what hangs by the rope"}"#, "--json"])
        
        // Then
        let similar = result.jsonObject()?["similar"] as? [[String: Any]] ?? []
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(similar.compactMap { row in row["id"] as? String } == ["harbor.pier"])
    }
    
    @Test("related takes the text as its argument, and records it as it does that of the JSON")
    func relatedTakesTheTextAsItsArgument() {
        // Given
        let text = "what hangs by the \"rope\""
        
        // When
        let argument = brain.run(["query", "related", text, "--json"])
        let json = brain.run(["query", "related", "--json"], standardInput: #"{"text":"what hangs by the \"rope\""}"#)
        let both = brain.run(["query", "related", text, "--input", "{}"])
        let bare = brain.run(["query", "related", "--input", text])
        
        // Then
        let record = brain.run(["query", "retrievals", "--since", "0", "--json"]).jsonArray() ?? []
        
        #expect(argument.succeeded, "\(argument.standardError)")
        let similar = [argument, json].map { result in
            (result.jsonObject()?["similar"] as? [[String: Any]] ?? []).compactMap { row in row["id"] as? String }
        }
        
        #expect(similar == [["harbor.pier"], ["harbor.pier"]])
        #expect(record.compactMap { row in row["text"] as? String } == [text, text])
        #expect(both.exitCode == 64)
        #expect(bare.exitCode == 2)
        #expect(bare.standardError.contains("query related \"<text>\""))
    }
    
    @Test("related refuses an input without a text, and records nothing of it", arguments: [
        ("{text: rope}", 2),
        (#"["rope"]"#, 2),
        (#"{"query":"rope"}"#, 1),
        (#"{"text":" "}"#, 1)
    ])
    func relatedRefusesAnInputWithoutAText(input: String, exitCode: Int32) {
        // Given
        
        // When
        let result = brain.run(["query", "related", "--input", input])
        
        // Then
        let record = brain.run(["query", "retrievals", "--since", "0", "--json"])
        
        #expect(result.exitCode == exitCode)
        #expect(!result.standardError.isEmpty)
        #expect(record.jsonArray()?.isEmpty == true, "\(record.standardOutput)")
    }
    
    @Test("related read as text gives the notes before what the text was taken for")
    func relatedTextStartsWithTheNotes() throws {
        // Given
        
        // When
        let result = brain.run(["query", "related", "--input", #"{"text":"what hangs by the rope"}"#])
        let text = result.standardOutput
        let note = try #require(text.range(of: "harbor.pier | "))
        let keywords = try #require(text.range(of: "keywords"))
        
        // Then
        #expect(note.lowerBound < keywords.lowerBound)
    }
    
    @Test("history gives what happened to a note")
    func historyGivesWhatHappened() {
        // Given
        
        // When
        let result = brain.run(["query", "history", "--id", "harbor.pier", "--json"])
        
        // Then
        #expect((result.jsonArray() ?? []).compactMap { row in row["kind"] as? String } == ["created"])
    }
    
    @Test("history tells of a split, a rename and a merge, and from what the note came")
    func historyTellsWhereANoteCameFrom() {
        // Given
        brain.applyOperations(##"""
            {"ops":[
              {"op":"create_note","id":"quay.whole","title":"Whole","summary":"s","tags":["quay"],"content":"## A\nx\n## B\ny\n## C\nz\n"},
              {"op":"split_note","from_id":"quay.whole","remainder":{"keep":true},"into":[
                {"id":"quay.a","title":"A","tags":["quay"],"summary":"s","sections":["## A"]},
                {"id":"quay.b","title":"B","tags":["quay"],"summary":"s","sections":["## B"]}]},
              {"op":"migrate_note","id":"quay.a","new_id":"quay.first"},
              {"op":"merge_notes","into_id":"quay.first","from_ids":["quay.b"],"merged_content":"x y","summary":"s","tags":["quay"]}
            ],"rationale":"test"}
            """##)
        
        // When
        let histories = ["quay.whole", "quay.first"].map { id in
            (brain.run(["query", "history", "--id", id, "--json"]).jsonArray() ?? []).reversed().map { row in
                "\(row["kind"] ?? "") \(row["reason"] ?? "")"
            }
        }
        
        // Then
        #expect(histories[0].last == "edited split_note into quay.a, quay.b")
        #expect(histories[1] == ["created split from quay.whole", "renamed from quay.a", "edited merge_notes from quay.b"])
    }
    
    @Test("lint fails for an error, and not for a warning")
    func lintFailsForAnError() {
        // Given
        let warned = brain.run(["query", "lint", "--json"])
        
        brain.applyOperations("""
            {"ops":[{"op":"create_note","id":"orchard.pear","title":"Pear","summary":"a fence left open",\
            "tags":["orchard"],"content":"## Fruit\\n```\\nnever closed\\n"}],"rationale":"test"}
            """)
        
        // When
        let failed = brain.run(["query", "lint", "--json"])
        
        // Then
        #expect(warned.jsonArray()?.isEmpty == false)
        #expect(warned.exitCode == 0, "\(warned.standardError)")
        #expect(failed.exitCode == 1)
        #expect(errors(failed) == ["fence-unclosed"])
    }
    
    @Test("enrichment counts the links that were proposed, by who proposed them")
    func enrichmentCountsProposedLinks() throws {
        // Given
        
        // When
        let result = brain.run(["query", "enrichment", "--json"])
        
        // Then
        let provenance = result.jsonObject()?["provenance"] as? [[String: Any]] ?? []
        let row = try #require(provenance.first)
        
        #expect(provenance.count == 1)
        #expect(row["provenance"] as? String == "test:fixture")
        #expect(row["assoc_edges"] as? Int == 1)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func set(_ field: String, to value: String, of id: String) {
        let result = brain.applyOperations(
            #"{"ops":[{"op":"set_frontmatter","id":"\#(id)","fields":{"\#(field)":"\#(value)"}}],"rationale":"test"}"#
        )
        
        #expect(result.succeeded, "\(result.standardError)")
    }
    
    private func counts(_ result: CLIResult) -> [String: Int] {
        let rows = result.jsonArrayOfArrays() ?? result.jsonObject()?["tree"] as? [[Any]] ?? []
        
        return rows.reduce(into: [:]) { counts, row in
            guard let id = row.first as? String, let count = row.last as? Int else { return }
            
            counts[id] = count
        }
    }
    
    private func errors(_ result: CLIResult) -> [String] {
        (result.jsonArray() ?? [])
            .filter { issue in issue["severity"] as? String == "error" }
            .compactMap { issue in issue["code"] as? String }
    }
}
