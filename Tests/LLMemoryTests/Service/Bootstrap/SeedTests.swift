//
//  SeedTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Seed Tests")
struct SeedTests {
    // MARK: - Property
    private let source = PackageSource()
    private let home: MemoryHome
    
    private let frontmatter = Frontmatter()
    
    private var seeding: Seeding { Seeding(layout: home.layout) }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the embedded seeds are byte-identical to the documents they were generated from")
    func embeddedSeedsMatchDocumentFiles() throws {
        // Given
        #expect(!Seed.notes.isEmpty, "no seed notes embedded")
        
        for seed in Seed.notes {
            // When
            let onDisk = try String(contentsOf: seedFile(seed.id), encoding: .utf8)
            
            // Then
            #expect(onDisk == seed.markdown,
                "\(seedFile(seed.id).path) and Seed.swift diverged: run tool/set-up.sh")
        }
    }
    
    @Test("the embedded set is exactly the document tree: nothing missing, nothing extra")
    func embeddedSeedsAreExactlyTheDocumentTree() throws {
        // Given
        let root = source.file("document/cortex")
        var onDisk = Set<String>()
        
        guard let walk = FileManager.default.enumerator(atPath: root.path) else {
            throw TestFailure("document/cortex is not readable at \(root.path)")
        }
        
        for case let relative as String in walk where relative.hasSuffix(".md") {
            onDisk.insert(root.appendingPathComponent(relative).standardized.path)
        }
        
        // When
        let embedded = Set(Seed.notes.map { seed in seedFile(seed.id).standardized.path })
        
        // Then
        #expect(!onDisk.isEmpty, "no documents found under \(root.path)")
        #expect(onDisk.subtracting(embedded).isEmpty,
            "documents no embedded seed addresses, run tool/set-up.sh: \(onDisk.subtracting(embedded).sorted())")
        #expect(embedded.subtracting(onDisk).isEmpty,
            "embedded seeds whose address holds no document: \(embedded.subtracting(onDisk).sorted())")
    }
    
    @Test("every seed reads without a fault, and is marked as a seed and locked")
    func everySeedIsMarked() throws {
        // Given
        for seed in Seed.notes {
            // When
            let (fields, _) = try frontmatter.parse(seed.markdown)
            
            // Then
            #expect(fields.seed, "\(seed.id)")
            #expect(fields.locked, "\(seed.id)")
        }
    }
    
    @Test("a fresh brain holds the shipped notes and no other")
    func freshBrainHoldsOnlyTheSeedNotes() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-tree", seeded: false)
        
        // When
        let result = brain.run(["query", "list", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids().sorted() == Seed.notes.map(\.id).sorted())
    }
    
    @Test("an edited seed note is restated, locked or not, and the run says which id it rewrote")
    func updateRestatesAnEditedSeedNote() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-edit", seeded: false)
        let seed = try firstSeed()
        let file = brain.file(home.layout.relativeFile(forId: seed.id))
        
        try (seed.markdown.replacingOccurrences(of: "locked: true", with: "locked: false") + "\nlocal addition.\n").write(to: file, atomically: true, encoding: .utf8)
        
        // When
        let result = brain.run(["update", "--json"])
        
        // Then
        let refreshed = result.jsonObject()?["refreshed"] as? [String] ?? []
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(refreshed.contains(seed.id), "an overwrite must be reported: \(result.standardOutput)")
        #expect(try String(contentsOf: file, encoding: .utf8) == seed.markdown)
    }
    
    @Test("a deleted seed note comes back on the next update")
    func updateReplantsADeletedSeedNote() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-delete", seeded: false)
        let seed = try firstSeed()
        let file = brain.file(home.layout.relativeFile(forId: seed.id))
        
        try FileManager.default.removeItem(at: file)
        
        // When
        let result = brain.run(["update", "--json"])
        
        // Then
        let planted = result.jsonObject()?["planted"] as? [String] ?? []
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(planted.contains(seed.id), "update must replant: \(result.standardOutput)")
        #expect(try String(contentsOf: file, encoding: .utf8) == seed.markdown)
    }
    
    @Test("the seed mark is projected onto the note row")
    func theSeedMarkIsProjected() throws {
        // Given
        _ = seeding.plant(force: false, seeded: [], now: home.now, db: try home.bootstrapScope())
        
        #expect(home.createNote(id: "orchard.mine", content: "## A\nmine\n").status == "ok")
        
        for seed in Seed.notes {
            try home.reindexFile(at: home.layout.file(forId: seed.id))
        }
        
        // When
        let marked = try home.read { database in
            try String.fetchAll(database, sql: "SELECT id FROM notes WHERE seed = 1 ORDER BY id")
        }
        let unmarked = try home.read { database in
            try String.fetchAll(database, sql: "SELECT id FROM notes WHERE seed = 0 ORDER BY id")
        }
        
        // Then
        #expect(marked == Seed.notes.map(\.id).sorted(), "\(marked)")
        #expect(unmarked == ["orchard.mine"], "an authored note must claim nothing: \(unmarked)")
    }
    
    @Test("a note at a seed address that does not claim to be seed notes stops the planting")
    func anUnmarkedNoteAtASeedAddressIsAConflict() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-conflict", seeded: false, seed: false)
        let seed = try firstSeed()
        let file = brain.file(home.layout.relativeFile(forId: seed.id))
        let mine = """
        ---
        title: mine
        priority: lazy
        tags: [flow]
        summary: I got here first
        ---

        ## Note
        authored, not shipped.
        """
        
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try mine.write(to: file, atomically: true, encoding: .utf8)
        
        // When
        let result = brain.run(["update", "--json"])
        
        // Then
        let conflicts = result.jsonObject()?["conflicts"] as? [String] ?? []
        
        #expect(!result.succeeded, "a conflict must exit 1")
        #expect(conflicts == [seed.id], "\(result.standardOutput)")
        #expect(try String(contentsOf: file, encoding: .utf8) == mine, "the note was overwritten")
        
        // When
        let forced = brain.run(["update", "--force", "--json"])
        
        #expect(forced.succeeded, "\(forced.standardError)")
        #expect(try String(contentsOf: file, encoding: .utf8) == seed.markdown)
        
        // Then
        let replaced = forced.jsonObject()?["replaced"] as? [String] ?? []
        let trashed = brain.file("cortex/.trash/\(seed.id.replacingOccurrences(of: ".", with: "/")).md")
        
        #expect(replaced == [seed.id], "\(forced.standardOutput)")
        #expect(FileManager.default.fileExists(atPath: trashed.path),
            "--force erased an authored note instead of trashing it")
        #expect(try String(contentsOf: trashed, encoding: .utf8).contains("I got here first"))
    }
    
    @Test("an id the release no longer ships is retired to the trash and reported")
    func aRetiredSeedIsTrashedAndReported() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-retire", seeded: false)
        let retired = brain.file(home.layout.relativeFile(forId: "innate.gone"))
        
        try FileManager.default.createDirectory(
            at: retired.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        ---
        title: gone
        priority: lazy
        tags: [flow]
        seed: true
        locked: true
        summary: shipped by a release that no longer ships it
        ---

        ## Note
        left behind.
        """.write(to: retired, atomically: true, encoding: .utf8)
        
        #expect(brain.applyOperations("""
            {"ops":[{"op":"create_note","id":"orchard.cites-gone","title":"t","tags":["flow"],\
            "summary":"s","content":"## A\\ncites `innate.gone`.\\n"}],"rationale":"test"}
            """).succeeded)
        
        #expect(brain.run(["index", "build"]).succeeded)
        
        // When
        let result = brain.run(["update", "--json"])
        
        // Then
        let reported = result.jsonObject()?["retired"] as? [String] ?? []
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(reported == ["innate.gone"], "\(result.standardOutput)")
        #expect(!FileManager.default.fileExists(atPath: retired.path))
        #expect(FileManager.default.fileExists(
            atPath: brain.file("cortex/.trash/innate/gone.md").path
        ), "a retired note is moved, not erased")
        
        let flagged = try brain.rows("SELECT note_id FROM ripple_flags ORDER BY note_id")
        
        #expect(flagged.contains("orchard.cites-gone"), "the citer was not flagged: \(flagged)")
    }
    
    @Test("a note the catalog calls seeded is left alone once the file no longer claims it")
    func retirementIsConfirmedAgainstTheFile() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-retire-claim", seeded: false)
        let file = brain.file(home.layout.relativeFile(forId: "innate.gone"))
        
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try """
        ---
        title: gone
        priority: lazy
        tags: [flow]
        seed: true
        summary: seeded for now
        ---

        ## Note
        left behind.
        """.write(to: file, atomically: true, encoding: .utf8)
        
        #expect(brain.run(["index", "build"]).succeeded)
        
        // When
        let mine = """
        ---
        title: gone
        priority: lazy
        tags: [flow]
        summary: mine now
        ---

        ## Note
        mine.
        """
        
        try mine.write(to: file, atomically: true, encoding: .utf8)
        
        let result = brain.run(["update", "--json"])
        
        // Then
        let reported = result.jsonObject()?["retired"] as? [String] ?? []
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(reported.isEmpty, "the file no longer claims to be seeded: \(result.standardOutput)")
        #expect(try String(contentsOf: file, encoding: .utf8) == mine)
    }
    
    @Test("--no-seed leaves the seed notes out, on init and on update alike")
    func noSeedSkipsPlanting() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-none", seeded: false, seed: false)
        let seed = try firstSeed()
        let file = brain.file(home.layout.relativeFile(forId: seed.id))
        
        #expect(!FileManager.default.fileExists(atPath: file.path), "--no-seed must not plant")
        
        // When
        let result = brain.run(["update", "--no-seed", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(!FileManager.default.fileExists(atPath: file.path), "--no-seed must not plant on update")
        
        // When
        let again = brain.run(["update", "--json"])
        
        #expect(again.succeeded, "\(again.standardError)")
        #expect(FileManager.default.fileExists(atPath: file.path),
            "a plain update must plant: \(again.standardOutput)")
    }
    
    @Test("update touches seed ids only: authored notes beside and beneath them are left alone")
    func updateLeavesAuthoredNotesAlone() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-seed-db", seeded: false)
        let seed = try firstSeed()
        
        #expect(brain.applyOperations("""
            {"ops":[{"op":"create_note","id":"orchard.tree","title":"t","tags":["flow"],\
            "summary":"s","content":"## A\\nleaves\\n"}],"rationale":"test"}
            """).succeeded)
        
        let authored = brain.noteURL(id: "orchard.tree")
        let before = try String(contentsOf: authored, encoding: .utf8)
        let beneath = brain.file(home.layout.relativeFile(forId: "\(seed.id).mine"))
        
        try FileManager.default.createDirectory(
            at: beneath.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        
        let mine = """
        ---
        title: mine
        priority: lazy
        tags: [flow]
        summary: authored under a seeded note's address
        ---

        ## Note
        not the release's.
        """
        
        try mine.write(to: beneath, atomically: true, encoding: .utf8)
        
        // When
        let result = brain.run(["update"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(try String(contentsOf: authored, encoding: .utf8) == before)
        #expect(try String(contentsOf: beneath, encoding: .utf8) == mine,
            "a note under a seeded note's address is not the release's to touch")
    }
    
    @Test("no operation gives a note the seed mark")
    func operationsCannotSetTheSeedMark() throws {
        // Given
        home.createNote(id: "orchard")
        
        // When
        let result = home.apply(["op": "set_frontmatter", "id": "orchard", "fields": ["seed": "true"]])
        
        // Then
        #expect(result.status != "ok")
        #expect(try !home.bodyText(of: "orchard").contains("seed:"))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func seedFile(_ id: String) -> URL {
        source.file("document/\(home.layout.relativeFile(forId: id))")
    }
    
    private func firstSeed() throws -> Seed.Note {
        guard let seed = Seed.notes.first else { throw TestFailure("no seed notes embedded") }
        
        return seed
    }
}
