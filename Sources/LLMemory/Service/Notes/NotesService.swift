//
//  NotesService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Body reads derive a retrieval record inside the read, and `RetrievalService` applies it after the read returns.
public struct NotesService: NotesServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    let retrieval: any RetrievalServiceable
    
    private let sectionEdit = SectionEdit()
    
    private let noteFile = NoteFile()
    
    private let template = Template()
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext, retrieval: any RetrievalServiceable) {
        self.storage = storage
        self.brain = brain
        self.retrieval = retrieval
    }
    
    // MARK: - Public
    public func get(
        ids: [String],
        sessionId: SessionId?
    ) async throws -> (found: [NoteView], missing: [String]) {
        let outcome = try await storage.readNotes { db in
            try get(db, ids: ids, sessionId: sessionId)
        }
        
        try await retrieval.applyRecord(outcome.record)
        
        return (outcome.found, outcome.missing)
    }
    
    public func getSections(
        id: String,
        sections: [String],
        sessionId: SessionId?
    ) async throws -> (note: NoteView, slices: [SectionSlice]) {
        let outcome = try await storage.readNotes { db in
            try getSections(db, id: id, sections: sections, sessionId: sessionId)
        }
        
        try await retrieval.applyRecord(outcome.record)
        
        return (outcome.note, outcome.slices)
    }
    
    public func getBudget(
        id: String,
        budget: Int,
        sessionId: SessionId?
    ) async throws -> (note: NoteView, cut: BudgetCut) {
        let outcome = try await storage.readNotes { db in
            try getBudget(db, id: id, budget: budget, sessionId: sessionId)
        }
        
        try await retrieval.applyRecord(outcome.record)
        
        return (outcome.note, outcome.cut)
    }
    
    public func toc(
        id: String,
        sessionId: SessionId?
    ) async throws -> (note: NoteView, entries: [TocEntry]) {
        let outcome = try await storage.readNotes { db in try toc(db, id: id, sessionId: sessionId) }
        
        try await retrieval.applyRecord(outcome.record)
        
        return (outcome.note, outcome.entries)
    }
    
    public func template(
        id: String,
        sessionId: SessionId?
    ) async throws -> (note: NoteView, frame: [TemplateFrameNode]) {
        let outcome = try await storage.readNotes { db in try template(db, id: id, sessionId: sessionId) }
        
        try await retrieval.applyRecord(outcome.record)
        
        return (outcome.note, outcome.frame)
    }
    
    public func list(
        priority: String?,
        tags: [String],
        fields: [NoteFieldFilter],
        actions: [String],
        stale: Bool,
        sourceStale: Bool,
        limit: Int?
    ) async throws -> [NoteListRow] {
        let filter = NoteListFilter(
            priority: priority,
            tags: tags,
            fields: fields,
            actions: actions,
            stale: stale,
            sourceStale: sourceStale,
            limit: limit
        )
        
        return try await storage.read { db in try list(db, filter) }
    }
    
    public func history(
        noteId: String,
        limit: Int
    ) async throws -> [NoteHistoryEvent] {
        try await storage.read { db in
            try FetchNoteHistoryOperation(noteId: noteId, limit: limit).execute(db)
        }
    }
    
    public func tree(prefix: String?) async throws -> [TreeRow] {
        try await storage.run(FetchTreeOperation(prefix: prefix))
    }
    
    public func structure(
        prefix: String?
    ) async throws -> StructureResult {
        try await storage.read { db in try structure(db, prefix: prefix) }
    }
    
    /// Refuses an action no note could name, since an empty answer would hide the slip.
    func list(_ db: StoreTransaction, _ filter: NoteListFilter) throws -> [NoteListRow] {
        for action in filter.actions where ActionName(action) == nil { throw NotesError.invalidAction(action) }
        
        return try ListNoteRowsOperation(filter).execute(db)
    }
    
    /// `sessionId` has no default on purpose. A caller that forgot it would silently lose the event's session
    /// attribution.
    func get(
        _ db: StoreTransaction,
        ids: [String],
        sessionId: SessionId?
    ) throws -> (found: [NoteView], missing: [String], record: RetrievalRecord?) {
        let (found, missing) = try open(db, ids: ids)
        let opened = found.map { note in (note, sectionEdit.wordCount(note.body)) }
        
        return (found, missing, record(.read(.whole), of: opened, sessionId: sessionId))
    }
    
    func getSections(
        _ db: StoreTransaction,
        id: String,
        sections: [String],
        sessionId: SessionId?
    ) throws -> (note: NoteView, slices: [SectionSlice], record: RetrievalRecord?) {
        let note = try open(db, id: id)
        
        var slices: [SectionSlice] = []
        
        for raw in sections {
            let path = try sectionEdit.parsePath(raw)
            let text = try sectionEdit.subtreeText(note.body, path: path)
            
            slices.append(SectionSlice(path: path.display(), text: text))
        }
        
        let givenWords = slices.reduce(0) { sum, slice in sum + sectionEdit.wordCount(slice.text) }
        
        return (note, slices, record(.read(.parts, parts: sections), of: [(note, givenWords)], sessionId: sessionId))
    }
    
    func getBudget(
        _ db: StoreTransaction,
        id: String,
        budget: Int,
        sessionId: SessionId?
    ) throws -> (note: NoteView, record: RetrievalRecord?, cut: BudgetCut) {
        let note = try open(db, id: id)
        
        let cut = budgetCut(of: note.body, budget: budget)
        
        return (note, record(.read(.budget), of: [(note, cut.shownWords)], sessionId: sessionId), cut)
    }
    
    func toc(
        _ db: StoreTransaction,
        id: String,
        sessionId: SessionId?
    ) throws -> (note: NoteView, entries: [TocEntry], record: RetrievalRecord?) {
        let note = try open(db, id: id)
        
        let (_, rows) = sectionEdit.sectionRows(note.body)
        let entries = rows.map { row in
            TocEntry(path: row.path, words: sectionEdit.wordCount(row.text))
        }
        
        return (note, entries, record(.read(.contents), of: [(note, 0)], sessionId: sessionId))
    }
    
    func template(
        _ db: StoreTransaction,
        id: String,
        sessionId: SessionId?
    ) throws -> (note: NoteView, frame: [TemplateFrameNode], record: RetrievalRecord?) {
        let note = try open(db, id: id)
        
        return (note, template.parseFrame(note.body), record(.read(.frame), of: [(note, 0)], sessionId: sessionId))
    }
    
    func structure(_ db: StoreTransaction, prefix: String?) throws -> StructureResult {
        let tree = try FetchTreeOperation(prefix: prefix).execute(db)
        let links = try LinkReader(plasticity: LinkPlasticity(brain.genes))
            .links(db, at: Int(Date().timeIntervalSince1970))
        var stats: PrefixStats? = nil
        
        if let prefix {
            stats = try PrefixStatsOperation(prefix: prefix).execute(db)
        }
        
        return StructureResult(tree: tree, distribution: try distribution(db, of: links), prefixStats: stats)
    }
    
    // MARK: - Private
    private func open(
        _ db: StoreTransaction,
        ids: [String]
    ) throws -> (found: [NoteView], missing: [String]) {
        let byId = try FetchNoteCatalogOperation(ids: ids).execute(db)
        var found: [NoteView] = []
        var missing: [String] = []
        
        for id in ids {
            let path = brain.layout.file(forId: id)
            
            guard let record = byId[id], let reading = try noteFile.readNoteIfPresent(at: path) else {
                missing.append(id)
                continue
            }
            
            found.append(
                NoteView(
                    id: id,
                    path: brain.layout.relative(of: path) ?? path.path,
                    frontmatter: NoteFrontmatter(reading.document),
                    body: reading.body,
                    hitCount: record.hitCount,
                    createdAt: record.createdAt,
                    editedAt: record.editedAt,
                    priority: record.priority
                )
            )
        }
        
        return (found, missing)
    }
    
    private func open(_ db: StoreTransaction, id: String) throws -> NoteView {
        let (found, missing) = try open(db, ids: [id])
        
        guard let note = found.first else { throw NotesError.unknownIds(missing) }
        
        return note
    }
    
    /// What opening these notes leaves behind, each with how many of its words the answer holds. One asked for twice is
    /// opened once, where it was first asked for, and gives what both hold.
    private func record(
        _ request: RetrievalRequest,
        of opened: [(note: NoteView, words: Int)],
        sessionId: SessionId?
    ) -> RetrievalRecord? {
        guard !opened.isEmpty else { return nil }
        
        let words = Dictionary(opened.map { note, words in (note.id, words) }, uniquingKeysWith: +)
        var seen = Set<String>()
        
        return RetrievalRecord(
            sessionId: sessionId,
            request: request,
            notes: opened
                .filter { note, _ in seen.insert(note.id).inserted }
                .map { note, _ in RetrievedNote(note.id, .opened, words: words[note.id]) }
        )
    }
    
    private func distribution(_ db: StoreTransaction, of links: [WeighedLink]) throws -> LinkDistribution {
        let degrees = links.flatMap { weighed in [weighed.link.source, weighed.link.destination] }
            .reduce(into: [String: Int]()) { degrees, id in degrees[id, default: 0] += 1 }
        let top = degrees
            .sorted { lhs, rhs in lhs.value != rhs.value ? lhs.value > rhs.value : lhs.key < rhs.key }
            .prefix(5)
        
        return LinkDistribution(
            links,
            topDegree: try top.map { id, degree in
                (id: id, title: try FetchNoteHeaderOperation(noteId: id).execute(db)?.title ?? "", degree: degree)
            }
        )
    }
    
    /// Cuts `body` to a word budget at a section boundary. A lone section that has subsections is cut at theirs. If the
    /// text before the first of them is over budget, or there is none and the first section is over, it cuts between
    /// lines and names that part in `truncatedWithin`. That cut keeps at least one line, even past the budget.
    private func budgetCut(of body: String, budget: Int) -> BudgetCut {
        let lines = body.textLines()
        let all = sectionEdit.splitSections(body)
        let totalWords = sectionEdit.wordCount(body)
        
        func maximal(in range: Range<Int>) -> [SectionEdit.Section] {
            var sections: [SectionEdit.Section] = []
            var cursor = range.lowerBound
            
            for section in all
            where section.lineStart >= cursor && section.lineEnd <= range.upperBound {
                sections.append(section)
                cursor = section.lineEnd
            }
            
            return sections
        }
        
        func heading(_ section: SectionEdit.Section) -> String {
            "\(String(repeating: "#", count: section.level)) \(section.title)"
        }
        
        var prefix = ""
        var units = maximal(in: 0..<lines.count)
        
        while units.count == 1, let only = units.first {
            let children = maximal(in: (only.lineStart + 1)..<only.lineEnd)
            
            if children.isEmpty { break }
            
            prefix = prefix.isEmpty ? heading(only) : prefix + " > " + heading(only)
            units = children
        }
        
        let unitPath: (SectionEdit.Section) -> String = { section in
            prefix.isEmpty ? heading(section) : prefix + " > " + heading(section)
        }
        let tops = units.map { section in
            (path: unitPath(section), start: section.lineStart, end: section.lineEnd)
        }
        
        func linePrefix(of range: Range<Int>, cap: Int) -> Int {
            var words = 0
            var end = range.lowerBound
            
            for index in range {
                let lineWords = sectionEdit.wordCount(lines[index])
                
                if end > range.lowerBound && words + lineWords > cap { break }
                
                words += lineWords
                end = index + 1
            }
            
            return end
        }
        
        let headEnd = tops.first?.start ?? lines.count
        let headWords = sectionEdit.wordCount(lines[..<headEnd].joined(separator: "\n"))
        
        if headWords > budget {
            let cut = linePrefix(of: 0..<headEnd, cap: budget)
            let shown = lines[..<cut].joined(separator: "\n")
            let name = prefix.isEmpty ? "(preamble)" : prefix
            
            return BudgetCut(
                shown: shown,
                shownSections: [],
                omitted: tops.map { top in
                    TocEntry(
                        path: top.path,
                        words: sectionEdit.wordCount(
                            lines[top.start..<top.end].joined(separator: "\n")
                        )
                    )
                },
                truncatedWithin: name,
                shownWords: sectionEdit.wordCount(shown),
                totalWords: totalWords
            )
        }
        
        var running = headWords
        var shownSections: [TocEntry] = []
        var omitted: [TocEntry] = []
        var cutAt: Int? = nil
        
        for top in tops {
            let words = sectionEdit.wordCount(lines[top.start..<top.end].joined(separator: "\n"))
            
            if cutAt == nil && running + words <= budget {
                running += words
                shownSections.append(TocEntry(path: top.path, words: words))
            } else {
                if cutAt == nil { cutAt = top.start }
                
                omitted.append(TocEntry(path: top.path, words: words))
            }
        }
        
        guard let cut = cutAt else {
            return BudgetCut(
                shown: body,
                shownSections: shownSections,
                omitted: [],
                truncatedWithin: nil,
                shownWords: totalWords,
                totalWords: totalWords
            )
        }
        
        if shownSections.isEmpty && running == 0, let first = tops.first {
            let end = linePrefix(of: first.start..<first.end, cap: budget)
            let shown = lines[..<end].joined(separator: "\n")
            
            return BudgetCut(
                shown: shown,
                shownSections: [],
                omitted: Array(omitted.dropFirst()),
                truncatedWithin: first.path,
                shownWords: sectionEdit.wordCount(shown),
                totalWords: totalWords
            )
        }
        
        return BudgetCut(
            shown: lines[..<cut].joined(separator: "\n"),
            shownSections: shownSections,
            omitted: omitted,
            truncatedWithin: nil,
            shownWords: running,
            totalWords: totalWords
        )
    }
}
