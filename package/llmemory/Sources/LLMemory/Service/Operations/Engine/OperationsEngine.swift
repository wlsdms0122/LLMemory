//
//  OperationsEngine.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

public struct OperationsEngine: Sendable {
    // MARK: - Property
    /// Each engine builds its own registry, because the lint scanner in it is bound to that engine's `brain`.
    let registry: HandlerRegistry
    
    private let lintRules: LintRuleRegistry
    
    private let sectionEdit = SectionEdit()
    
    private let frontmatter = Frontmatter()
    
    private let noteFile = NoteFile()
    
    private let template = Template()
    
    private let frames = TemplateFrames()
    
    private let changeRecorder = NoteChangeRecorder()
    
    let keywords: any KeywordExtracting
    
    private let reminder: ActionReminder
    /// The enrichment keys and defaults have one owner; this resolves them
    /// from this brain each time they are needed.
    var enrichment: EnrichmentTuning { EnrichmentTuning(brain.genes) }
    
    let brain: BrainContext
    
    // MARK: - Initializer
    init(lintRules: LintRuleRegistry, keywords: any KeywordExtracting, brain: BrainContext) {
        self.registry = HandlerRegistry(lint: LintScanner(rules: lintRules, brain: brain))
        self.lintRules = lintRules
        self.keywords = keywords
        self.brain = brain
        self.reminder = ActionReminder(brain)
    }
    
    // MARK: - Public
    /// The same engine for another brain.
    func bound(to brain: BrainContext) -> OperationsEngine {
        OperationsEngine(lintRules: lintRules, keywords: keywords, brain: brain)
    }
    
    /// The one place the raw payload string re-enters the [String: Any] world.
    func decodePayload(_ json: String) -> [String: Any]? {
        guard
            let data = json.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data),
            let payload = object as? [String: Any]
        else { return nil }
        
        return payload
    }
    
    func operationNames() -> [String] {
        registry.names
    }
    
    func operationSchema(_ name: String) -> OperationSchema? {
        registry[name]?.schema
    }
    
    /// The names the operations of a payload give, each an action its caller takes.
    func actions(of payload: [String: Any]) -> [String] {
        (payload["ops"] as? [[String: Any]] ?? []).compactMap { fields in OperationPayload(fields).name }
    }
    
    /// Must run inside the caller's write scope. `OperationsService` provides the cross-process write lock through
    /// `storage.write`.
    public func apply(
        _ db: StoreTransaction,
        _ payload: [String: Any],
        sessionId: SessionId? = nil,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) -> OperationsResult {
        let rationale = payload["rationale"] as? String ?? ""
        
        guard let operations = payload["ops"] as? [[String: Any]], !operations.isEmpty else {
            return OperationsResult(
                status: "rejected",
                operationResults: [],
                error: "ops must be non-empty list",
                rejectedIndex: nil,
                rationale: rationale,
                recoveryFailed: []
            )
        }
        
        var result: OperationsResult
        
        do {
            result = try applySequence(
                db,
                operations: operations.map(OperationPayload.init),
                sessionId: sessionId,
                rationale: rationale,
                now: now
            )
        } catch {
            result = OperationsResult(
                status: "failed",
                operationResults: [],
                error: "\(error)",
                rejectedIndex: nil,
                rationale: rationale,
                recoveryFailed: []
            )
        }
        
        // The files are written by now, so a reminder that fails is not a failure of what was applied.
        do {
            result.governedBy = try reminder.remind(db, of: actions(of: payload), sessionId: sessionId, now: now)
        } catch {
            result.degradedPasses.append("reminder: \(error)")
        }
        
        return result
    }
    
    // MARK: - Private
    /// Validates, takes snapshots, runs the operations in a savepoint and checks what they left.
    private func applySequence(
        _ db: StoreTransaction,
        operations: [OperationPayload],
        sessionId: SessionId?,
        rationale: String,
        now: Int
    ) throws -> OperationsResult {
        try LinkLearner(brain).learn(db, now: now)
        
        let applyContext = HandlerContext(now: now, brain: brain)
        
        let bound: [BoundOperation]
        
        do {
            bound = try bind(operations)
        } catch {
            return rejected(
                message: error.message,
                index: error.index,
                rationale: rationale,
                recoveryFailed: []
            )
        }
        
        let journal = brain.layout.journal
        let journalId = try journal.begin()
        var snapshots: [FileSnapshot] = []
        var results: [OperationOutcome] = []
        var danglingCitations: [DanglingCitation] = []
        var removedSections: [RemovedSection] = []
        var standingFlags: [StandingFlag] = []
        let eagerBefore = (try? CountEagerNotesOperation().execute(db)) ?? 0
        let applied: Result<Void, any Error>
        
        do {
            applied = try db.savepoint {
                for (index, operation) in bound.enumerated() {
                    do {
                        let rejection = try fileGate(operation, context: applyContext, db: db)
                            ?? operation.handler.validate(operation.payload, applyContext, db)
                        
                        if let rejection {
                            throw ApplyRollback.rejected(index: index, message: "op[\(index)] \(operation.name): \(rejection)")
                        }
                        
                        let files = try operation.handler.touches(operation.payload, applyContext, db)
                        
                        try changeRecorder.recordHandEdits(db, brain, files: files, at: now)
                        
                        for file in files
                        where !snapshots.contains(where: { snapshot in snapshot.file.path == file.path }) {
                            let snapshot = try FileSnapshot(of: file)
                            
                            try journal.record(snapshot, at: brain.layout.requireRelative(of: file))
                            snapshots.append(snapshot)
                        }
                        
                        removedSections += try operation.handler.removes(operation.payload, applyContext, db)
                        results.append(try dispatchApply(operation, context: applyContext, db: db))
                    } catch let rollback as ApplyRollback {
                        throw rollback
                    } catch let conflict as SplitConflict {
                        throw ApplyRollback.conflict(index: index, conflict)
                    } catch let error as SectionError {
                        throw ApplyRollback.rejected(index: index, message: "op[\(index)] \(operation.name): \(error)")
                    } catch {
                        throw ApplyRollback.failed(index: index, message: "\(operation.name): \(error)")
                    }
                }
                
                let affected = snapshots.map(\.file)
                
                if let sectionError = checkSectionInvariants(affected: affected, operations: bound, snapshots: snapshots) {
                    throw ApplyRollback.rejected(index: nil, message: sectionError)
                }
                
                if let templateError = checkTemplateFrames(affected: affected, db: db) {
                    throw ApplyRollback.rejected(index: nil, message: templateError)
                }
                
                if let capError = checkEagerCap(db: db, before: eagerBefore) {
                    throw ApplyRollback.rejected(index: nil, message: capError)
                }
                
                danglingCitations = try citations(ofNotesEndedBy: bound, snapshots: snapshots, db: db)
                standingFlags = try flags(ofNotesDismissedBy: bound, db: db)
                
                try SetMetaValueOperation(key: JournalKey.id, value: journalId).execute(db)
            }
        } catch {
            applied = .failure(error)
        }
        
        if case let .failure(ApplyRollback.conflict(index, conflict)) = applied {
            let recovery = restore(snapshots)
            
            return OperationsResult(
                status: "conflict",
                operationResults: [],
                error: "split_note '\(conflict.fromId)' has \(conflict.unresolved.count) artifact(s) whose ownership across the new notes is a semantic call. Re-issue with `routing` assigning each to children (to:[\"id\"]), copying (to:[\"a\",\"b\"]), or dropping (to:[]). Omitted artifacts are dropped; cooccur/reference are auto-handled.",
                rejectedIndex: index,
                rationale: rationale,
                recoveryFailed: recovery,
                conflict: conflict
            )
        }
        
        if case let .failure(ApplyRollback.rejected(index, message)) = applied {
            return rejected(
                message: message,
                index: index,
                rationale: rationale,
                recoveryFailed: restore(snapshots)
            )
        }
        
        if case let .failure(error) = applied {
            let (index, message) = if case let ApplyRollback.failed(index, message) = error {
                (index as Int?, message)
            } else {
                (nil as Int?, "savepoint failed: \(error)")
            }
            
            return OperationsResult(
                status: "failed",
                operationResults: [],
                error: message,
                rejectedIndex: index,
                rationale: rationale,
                recoveryFailed: restore(snapshots)
            )
        }
        
        var degradedPasses: [String] = []
        let touched = enrichmentTouchedNotes(bound)
        
        if !touched.isEmpty {
            // Best-effort, but atomically so: a failed validation pass rolls back whole.
            if case let .failure(error)? =
                try? db.savepoint({
                    try TermValidator(keywords: keywords, tuning: enrichment).validate(db, noteIds: touched)
                }) {
                degradedPasses.append("term_validation: \(error)")
            }
        }
        
        return OperationsResult(
            status: "ok",
            operationResults: results,
            error: "",
            rejectedIndex: nil,
            rationale: rationale,
            recoveryFailed: [],
            degradedPasses: degradedPasses,
            danglingCitations: danglingCitations,
            removedSections: removedSections,
            standingFlags: standingFlags
        )
    }
    
    private func flags(ofNotesDismissedBy operations: [BoundOperation], db: StoreTransaction) throws -> [StandingFlag] {
        try Set(operations.flatMap { operation in operation.handler.dismisses(operation.payload) }).sorted()
            .flatMap { noteId in
                try FetchNoteFlagsOperation(noteId: noteId).execute(db)
                    .map { flag in StandingFlag(id: noteId, kind: flag.kind, reason: flag.reason) }
            }
    }
    
    /// The citations left of every note that the request ended, or whose file it touched, and that is no note after it.
    private func citations(
        ofNotesEndedBy operations: [BoundOperation],
        snapshots: [FileSnapshot],
        db: StoreTransaction
    ) throws -> [DanglingCitation] {
        let ended = operations.flatMap { operation in operation.handler.ends(operation.payload) }
        let touched = snapshots.compactMap { snapshot in brain.layout.id(ofFile: snapshot.file) }
        
        return try Set(ended + touched).sorted().flatMap { formerId -> [DanglingCitation] in
            if try NoteExistsOperation(nid: formerId).execute(db) { return [] }
            
            return try FetchCitingNoteIdsOperation(marker: formerId).execute(db)
                .map { citer in DanglingCitation(id: citer, cites: formerId) }
        }
    }
    
    private func enrichmentTouchedNotes(_ operations: [BoundOperation]) -> [String] {
        var touched = Set<String>()
        
        for operation in operations {
            switch operation.name {
            case "add_retrieval_terms":
                if let noteId = operation.payload["id"] as? String, !noteId.isEmpty { touched.insert(noteId) }
            
            case "split_note":
                for child in (operation.payload["into"] as? [[String: Any]]) ?? [] {
                    if let childId = child["id"] as? String, !childId.isEmpty {
                        touched.insert(childId)
                    }
                }
            
            default:
                break
            }
        }
        
        return Array(touched)
    }
    
    /// Finds the handler of each operation, and refuses what can be refused before any of them is done, whatever those
    /// before it leave.
    private func bind(_ operations: [OperationPayload]) throws(FormRejection) -> [BoundOperation] {
        // Making the folder again would have the next reading take every note it had for away.
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: brain.layout.cortexRoot.path)
        } catch {
            let fault = BrainLayoutError.unreadableFolder(path: "cortex", reason: error.localizedDescription)
            
            throw FormRejection(index: nil, message: "\(fault)")
        }
        
        var bound: [BoundOperation] = []
        
        for (index, operation) in operations.enumerated() {
            guard let name = operation.name, let handler = registry[name] else {
                let names = registry.names.joined(separator: ", ")
                
                throw FormRejection(
                    index: index,
                    message: "op[\(index)] unknown: \(operation["op"] ?? "nil") (there are: \(names))"
                )
            }
            
            if let message = handler.schema.missingRequiredField(in: operation) {
                throw FormRejection(
                    index: index,
                    message: "op[\(index)] \(name): \(message) (see `operations describe \(name)`)"
                )
            }
            
            if let field = handler.schema.mistypedText(in: operation) {
                throw FormRejection(index: index, message: "op[\(index)] \(name): '\(field)' must be a string")
            }
            
            bound.append(BoundOperation(name: name, payload: operation, handler: handler))
        }
        
        return bound
    }
    
    private func rejected(
        message: String,
        index: Int?,
        rationale: String,
        recoveryFailed: [String]
    ) -> OperationsResult {
        OperationsResult(
            status: "rejected",
            operationResults: [],
            error: message,
            rejectedIndex: index,
            rationale: rationale,
            recoveryFailed: recoveryFailed
        )
    }
    
    /// Refuses a file that says it is its user's alone, one with a line that says nothing, which writing it again would
    /// lose, and one that is not where the operation needs it. Asked of the files as they are, since a user changes them
    /// by hand.
    private func fileGate(
        _ operation: BoundOperation,
        context: HandlerContext,
        db: StoreTransaction
    ) throws -> String? {
        let ended = operation.handler.ends(operation.payload)
        let files = try operation.handler.touches(operation.payload, context, db)
            .sorted { lhs, rhs in lhs.path.utf8.lexicographicallyPrecedes(rhs.path.utf8) }
        
        for url in files {
            let reading: NoteReading?
            do {
                reading = try noteFile.readNoteIfPresent(at: url)
            } catch {
                return "\(error)"
            }
            
            if reading?.document.locked == true, let noteId = brain.layout.id(ofFile: url) {
                return "note is locked (human-only). Edit the file directly, not via ops: \(noteId)"
            }
            
            if let noteId = brain.layout.id(ofFile: url) {
                if brain.layout.isBelowLink(url) {
                    return "\(brain.layout.relativeFile(forId: noteId)) is below a folder that is a symbolic link, which no reading enters"
                }
                
                if reading == nil, !ended.contains(noteId),
                    try NoteExistsOperation(nid: noteId).execute(db) {
                    return "the file of \(noteId) is not there: \(brain.layout.relativeFile(forId: noteId))"
                }
            }
            
            guard let fault = reading?.faults.first else { continue }
            
            return "\(brain.layout.relative(of: url) ?? url.path) \(fault). "
                + "The operation would write the file without that line, so mend it in the file first"
        }
        
        return nil
    }
    
    /// Puts every file back as it was. Returns those that are not, which whoever made the request is told of, so the
    /// journal has nothing left to do.
    private func restore(_ snapshots: [FileSnapshot]) -> [String] {
        defer { try? brain.layout.journal.end() }
        
        let failed = unrestored(snapshots.filter { snapshot in snapshot.content != .absent })
        let made = snapshots.filter { snapshot in snapshot.content == .absent }
        
        // A file the request made may be the only one left that holds the text of one that could not be put back.
        guard failed.isEmpty else {
            return failed + made.map(\.file).filter { file in (try? NoteFile().isPresent(at: file)) != false }.map(\.path)
        }
        
        return unrestored(made)
    }
    
    /// Puts the files back, the last written first, and returns those that could not be.
    private func unrestored(_ snapshots: [FileSnapshot]) -> [String] {
        snapshots.reversed().compactMap { snapshot in
            do {
                try snapshot.restore(with: brain.layout.writer)
                
                return nil
            } catch {
                return snapshot.file.path
            }
        }
    }
    
    /// Refuses a section path that is there twice in a live note and was not before. A note may keep one it had, so that
    /// it can still be edited, moved, deleted and restored.
    private func checkSectionInvariants(
        affected: [URL],
        operations: [BoundOperation],
        snapshots: [FileSnapshot]
    ) -> String? {
        let formerIds = formerIds(operations)
        var violations: [String] = []
        
        for url in affected {
            guard let noteId = brain.layout.id(ofFile: url) else { continue }
            
            let body: String
            do {
                guard let read = try noteFile.readNoteIfPresent(at: url) else { continue }
                
                body = read.body
            } catch {
                violations.append("\(noteId): unreadable after apply, section invariant unverifiable: \(error)")
                continue
            }
            
            let collisions = sectionEdit.findPathCollisions(body)
            
            if collisions.isEmpty { continue }
            
            var existingPaths = Set<String>()
            
            if let textBefore = textBefore(formerIds[noteId] ?? noteId, in: snapshots),
                let (_, bodyBefore) = try? frontmatter.parse(textBefore) {
                existingPaths = Set(
                    sectionEdit.findPathCollisions(bodyBefore).map { collision in
                        collision.path.display()
                    }
                )
            }
            
            let introduced = collisions.filter { collision in
                !existingPaths.contains(collision.path.display())
            }
            
            if introduced.isEmpty { continue }
            
            let details = introduced
                .map { collision in collision.display() }
                .joined(separator: "; ")
            violations.append("\(noteId): section path collision: \(details)")
        }
        
        if !violations.isEmpty {
            return "section invariant violated: " + violations.joined(separator: " | ")
        }
        
        return nil
    }
    
    /// The id each note that was given another one had before the request.
    private func formerIds(_ operations: [BoundOperation]) -> [String: String] {
        operations.reduce(into: [:]) { formerIds, operation in
            guard operation.name == "migrate_note",
                let id = operation.payload["id"] as? String,
                let newId = operation.payload["new_id"] as? String
            else {
                return
            }
            
            formerIds[newId] = formerIds.removeValue(forKey: id) ?? id
        }
    }
    
    /// What a note said before the request, from its own file or, where it had none, from the trash.
    private func textBefore(_ noteId: String, in snapshots: [FileSnapshot]) -> String? {
        let trashLookup = TrashedNoteLookup(layout: brain.layout)
        let live = snapshots.filter { snapshot in brain.layout.id(ofFile: snapshot.file) == noteId }
        let trashed = snapshots.filter { snapshot in
            snapshot.file.path.contains("/.trash/") && trashLookup.trashStemId(snapshot.file) == noteId
        }
        
        return (live + trashed).lazy.compactMap(\.text).first
    }
    
    private func checkTemplateFrames(affected: [URL], db: StoreTransaction) -> String? {
        var toCheck: [URL] = []
        var seen = Set<String>()
        
        func enqueue(_ url: URL) {
            if seen.insert(url.path).inserted { toCheck.append(url) }
        }
        
        var affectedIds: [String] = []
        
        // An id is a note's whole address and the file name is only its last part, so take the id from
        // `brain.layout.id(ofFile:)`. With the file name, the lookup of a nested template's dependents would find
        // nothing, and the frame check would pass without an error.
        for path in affected where path.pathExtension == "md" {
            enqueue(path)
            
            if let noteId = brain.layout.id(ofFile: path) { affectedIds.append(noteId) }
        }
        
        var violations: [String] = []
        
        if !affectedIds.isEmpty {
            do {
                let dependents = try FetchTemplateDependentNoteIdsOperation(templateIds: affectedIds).execute(db)
                
                for noteId in dependents { enqueue(brain.layout.file(forId: noteId)) }
            } catch {
                violations.append("template reverse-dependency lookup failed: \(error)")
            }
        }
        
        for path in toCheck {
            if path.path.contains("/.trash/") { continue }
            
            let document: FrontmatterDocument
            let body: String
            do {
                guard let read = try noteFile.readNoteIfPresent(at: path) else { continue }
                
                (document, body) = (read.document, read.body)
            } catch {
                let noteId = brain.layout.id(ofFile: path) ?? path.lastPathComponent
                violations.append("\(noteId): unreadable, template frame unverifiable: \(error)")
                continue
            }
            
            guard let templateId = document.template, !templateId.isEmpty else { continue }
            
            let noteId = brain.layout.id(ofFile: path) ?? path.lastPathComponent
            
            guard let frame = (try? frames.frame(db, brain, templateId: templateId)) ?? nil else {
                violations.append("\(noteId): unknown template '\(templateId)'")
                continue
            }
            
            if let violation = template.validate(documentBody: body, frame: frame) {
                violations.append("\(noteId) [template \(templateId)]: \(violation)")
            }
        }
        
        if !violations.isEmpty {
            return "template frame violated: " + violations.joined(separator: " | ")
        }
        
        return nil
    }
    
    private func checkEagerCap(db: StoreTransaction, before: Int) -> String? {
        let cap = brain.genes.int("eager.max_count")
        let after = (try? CountEagerNotesOperation().execute(db)) ?? 0
        
        if after > cap && after > before {
            return "eager cap exceeded (\(after)/\(cap)): use priority=lazy (eager is the per-session BOOT working set)"
        }
        
        return nil
    }
    
    private func dispatchApply(_ operation: BoundOperation, context: HandlerContext, db: StoreTransaction) throws -> OperationOutcome {
        let raw = try operation.handler.write(operation.payload, context, db)
        var paths: [String] = []
        
        if let rawPaths = raw["paths"] as? [Any] {
            paths = rawPaths.map { path in "\(path)" }
        }
        
        if let path = raw["path"] as? String, !path.isEmpty {
            paths.insert(path, at: 0)
        }
        
        let ids = (raw["ids"] as? [Any])?.compactMap { id in id as? String } ?? []
        
        return OperationOutcome(
            operation: operation.name,
            status: raw["status"] as? String ?? "ok",
            note: raw["note"] as? String ?? "",
            paths: paths,
            ids: ids
        )
    }
}
