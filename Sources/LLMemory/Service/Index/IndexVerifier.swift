//
//  IndexVerifier.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import enum SQLiteKit.SchemaDifference

/// Whether the index says what the cortex says. It reports every disagreement as a line and repairs none.
struct IndexVerifier: Sendable {
    // MARK: - Property
    private let frontmatter = Frontmatter()
    private let noteFile = NoteFile()
    
    // MARK: - Initializer
    // MARK: - Public
    func verify(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        level: IntegrityLevel = .l1
    ) throws -> (ok: Bool, msgs: [String]) {
        var messages = try FetchSchemaDifferencesOperation().execute(db).map(line)
        
        if level.rawValue >= IntegrityLevel.l1.rawValue {
            // Keyed by the id the file's own location spells, so a file whose frontmatter disagrees surfaces as a
            // mismatch rather than as two ghosts.
            var files: [String: URL] = [:]
            
            for (file, relativePath) in try brain.layout.scanNotes() {
                guard let id = brain.layout.id(ofFile: file) else {
                    messages.append("L1\tunaddressable\t\(relativePath)")
                    continue
                }
                
                files[id] = file
            }
            
            let notes = Dictionary(
                uniqueKeysWithValues: try FetchIndexedNotesOperation().execute(db).map { note in (note.id, note) }
            )
            
            messages += verifyPopulation(files: files, notes: notes)
            
            if level.rawValue >= IntegrityLevel.l2.rawValue {
                let projection = try FetchIndexProjectionOperation().execute(db)
                
                messages += verifyContent(files: files, notes: notes, projection: projection, layout: brain.layout)
                messages += verifyFTS(noteIds: Set(notes.keys), projection: projection)
                messages += verifyLinks(projection)
                
                if level.rawValue >= IntegrityLevel.l3.rawValue {
                    let vocabulary = try FetchTagVocabularyOperation().execute(db)
                    
                    messages += verifyVocabulary(notes: notes, projection: projection, vocabulary: vocabulary)
                    messages += try verifyEagerCount(db, cap: brain.config.getInt("eager.max_count", default: 20))
                }
            }
        }
        
        return (messages.isEmpty, messages)
    }
    
    // MARK: - Private
    private func line(_ difference: SchemaDifference) -> String {
        switch difference {
        case let .definitionMismatch(table):
            return "L0\tddl-mismatch\t\(table)\t(CHECK/FK/FTS/type definition differs from code schema)"
            
        case let .tableMissing(table):
            return "L0\ttable-missing\t\(table)"
            
        case let .tableUnexpected(table):
            return "L0\ttable-unexpected\t\(table)"
            
        case let .columnMissing(table, column):
            return "L0\tcolumn-missing\t\(table).\(column)"
            
        case let .columnUnexpected(table, column):
            return "L0\tcolumn-unexpected\t\(table).\(column)"
            
        case let .indexMissing(table, index):
            return "L0\tindex-missing\t\(table).\(index)"
            
        case let .indexUnexpected(table, index):
            return "L0\tindex-unexpected\t\(table).\(index)"
            
        case let .triggerMissing(table, trigger):
            return "L0\ttrigger-missing\t\(table).\(trigger)"
            
        case let .triggerUnexpected(table, trigger):
            return "L0\ttrigger-unexpected\t\(table).\(trigger)"
        }
    }
    
    private func verifyPopulation(files: [String: URL], notes: [String: IndexedNote]) -> [String] {
        let missing = Set(files.keys).subtracting(notes.keys).sorted()
        let orphans = Set(notes.keys).subtracting(files.keys).sorted()
        
        return missing.map { id in "L1\tmissing-in-db\t\(id)" }
            + orphans.map { id in "L1\torphan-in-db\t\(id)" }
    }
    
    private func verifyContent(
        files: [String: URL],
        notes: [String: IndexedNote],
        projection: IndexProjection,
        layout: BrainLayout
    ) -> [String] {
        let references = projection.links
            .filter { link in link.kind == LinkKind.reference.rawValue }
            .reduce(into: [String: Set<String>]()) { references, link in
                references[link.src, default: []].insert(link.dst)
            }
        
        return files.sorted { lhs, rhs in lhs.key < rhs.key }
            .flatMap { id, file -> [String] in
                let contents: Data
                
                do {
                    contents = try noteFile.contents(of: file)
                } catch {
                    return ["L2\tfile-unreadable\t\(id)\t\(error)"]
                }
                
                let reading = frontmatter.read(contents)
                let fields = reading.document
                let faults = reading.faults.map { fault in "L2\tfile-fault\t\(id)\t\(fault)" }
                
                guard let note = notes[id] else { return faults }
                
                return faults
                    + verifyFields(fields, note: note)
                    + verifyTags(fields, note: note, indexed: projection.tagsByNote[id] ?? [])
                    + verifyExtra(fields, note: note, indexed: projection.extraByNote[id] ?? [:])
                    + verifyActions(fields, note: note, indexed: projection.actionsByNote[id] ?? [])
                    + verifyReferences(
                        cited: noteFile.citations(in: reading.body).subtracting([id]).filter { id in notes[id] != nil },
                        note: note,
                        indexed: references[id] ?? [],
                        relativePath: layout.relativeFile(forId: id)
                    )
                    + verifyHash(contents, note: note)
            }
    }
    
    private func verifyFields(_ fields: FrontmatterDocument, note: IndexedNote) -> [String] {
        [
            ("title", fields.title, note.title),
            ("summary", fields.summary, note.summary ?? ""),
            ("priority", fields.priority, note.priority)
        ]
            .filter { _, file, indexed in file != indexed }
            .map { name, file, indexed in
                "L2\tfield-mismatch\t\(note.id)\t\(name): file='\(file)' db='\(indexed)'"
            }
    }
    
    private func verifyTags(_ fields: FrontmatterDocument, note: IndexedNote, indexed: Set<String>) -> [String] {
        let declared = Set(fields.tags)
        
        guard declared != indexed else { return [] }
        
        let onlyFile = declared.subtracting(indexed).sorted()
        let onlyDB = indexed.subtracting(declared).sorted()
        
        return ["L2\ttag-mismatch\t\(note.id)\tonly_in_file=\(onlyFile) only_in_db=\(onlyDB)"]
    }
    
    // The content hash only proves the file has not moved since indexing, not that the projection wrote what the
    // file says.
    private func verifyExtra(
        _ fields: FrontmatterDocument,
        note: IndexedNote,
        indexed: [String: String]
    ) -> [String] {
        guard fields.extra != indexed else { return [] }
        
        let detail = Set(fields.extra.keys).union(indexed.keys)
            .filter { key in fields.extra[key] != indexed[key] }
            .sorted()
            .map { key in
                "\(key): file=\(fields.extra[key].map { value in "'\(value)'" } ?? "-")"
                    + " db=\(indexed[key].map { value in "'\(value)'" } ?? "-")"
            }
        
        return ["L2\textra-mismatch\t\(note.id)\t\(detail.joined(separator: ", "))"]
    }
    
    private func verifyActions(_ fields: FrontmatterDocument, note: IndexedNote, indexed: Set<String>) -> [String] {
        let declared = Set(fields.governs)
        
        guard declared != indexed else { return [] }
        
        return ["L2\taction-mismatch\t\(note.id)\tfile=\(declared.sorted()) db=\(indexed.sorted())"]
    }
    
    /// `cited` holds only the notes there are, since a citation of any other id makes no link.
    private func verifyReferences(
        cited: Set<String>,
        note: IndexedNote,
        indexed: Set<String>,
        relativePath: String
    ) -> [String] {
        guard cited != indexed else { return [] }
        
        let onlyFile = cited.subtracting(indexed).sorted()
        let onlyDB = indexed.subtracting(cited).sorted()
        
        return [
            "L2\treference-mismatch\t\(note.id)\tonly_in_file=\(onlyFile) only_in_db=\(onlyDB)"
                + " (run index build --path \(relativePath))"
        ]
    }
    
    private func verifyHash(_ contents: Data, note: IndexedNote) -> [String] {
        guard noteFile.contentHash(contents) != note.contentHash else { return [] }
        
        return [
            "L2\tstale-content\t\(note.id)\t(file text differs from indexed projection — reindex needed)"
        ]
    }
    
    private func verifyFTS(noteIds: Set<String>, projection: IndexProjection) -> [String] {
        let missing = noteIds.subtracting(projection.ftsIds).sorted()
        let headless = projection.ftsIds.subtracting(projection.ftsHeadIds).sorted()
        
        return missing.map { id in "L2\tfts-missing\t\(id)" }
            + headless.map { id in "L2\tfts-headless\t\(id)\t(no head row — run index build --rebuild)" }
    }
    
    private func verifyLinks(_ projection: IndexProjection) -> [String] {
        projection.links.flatMap { link -> [String] in
            let edge = "\(link.src)->\(link.dst)/\(link.kind)"
            
            return (projection.identities.contains(link.src) ? [] : ["L2\tlink-src-missing\t\(edge)"])
                + (projection.identities.contains(link.dst) ? [] : ["L2\tlink-dst-missing\t\(edge)"])
        }
    }
    
    private func verifyVocabulary(
        notes: [String: IndexedNote],
        projection: IndexProjection,
        vocabulary: TagVocabulary
    ) -> [String] {
        let noteMessages = notes.values
            .sorted { lhs, rhs in lhs.id < rhs.id }
            .flatMap { note -> [String] in
                (projection.tagsByNote[note.id] ?? []).subtracting(vocabulary.tags).sorted()
                    .map { tag in "L3\ttag-not-in-vocab\t\(note.id)\t\(tag)" }
            }
        let aliasMessages = vocabulary.aliases
            .filter { _, canonical in !vocabulary.tags.contains(canonical) }
            .sorted { lhs, rhs in lhs.key < rhs.key }
            .map { alias, canonical in "L3\talias-canonical-missing\t\(alias)\t-> \(canonical)" }
        let kindMessages = Set(projection.links.map(\.kind)).sorted()
            .filter { kind in LinkKind(rawValue: kind) == nil }
            .map { kind in "L3\tinvalid-link-kind\t\(kind)" }
        
        return noteMessages + aliasMessages + kindMessages
    }
    
    private func verifyEagerCount(_ db: StoreTransaction, cap: Int) throws -> [String] {
        let count = try CountEagerNotesOperation().execute(db)
        
        return count > cap ? ["L3\teager-cap-exceeded\t\(count)/\(cap)"] : []
    }
}
