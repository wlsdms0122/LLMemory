//
//  OperationsEngine.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

public struct OperationsEngine: Sendable {
    // MARK: - Property
    // Assembled with the engine — handlers needing a collaborator captured
    // it at wiring time, so the registry is per-engine, not process-global.
    let registry: HandlerRegistry
    
    private let bodyProjection = BodyProjection()
    
    
    private let sectionEdit = SectionEdit()
    
    private let frontmatter = Frontmatter()
    
    private let noteFile = NoteFile()
    
    private let template = Template()

    private let frames = TemplateFrames()
    
    let keywords: any KeywordExtracting
    
    private let reminder: ActionReminder
    // The enrichment keys and defaults have one owner; this resolves them
    // from this brain each time they are needed.
    var enrichment: EnrichmentTuning { EnrichmentTuning(brain.config) }

    let brain: BrainContext

    // MARK: - Initializer
    init(lint: any LintScanning, keywords: any KeywordExtracting, brain: BrainContext) {
        self.registry = HandlerRegistry(lint: lint)
        self.keywords = keywords
        self.brain = brain
        self.reminder = ActionReminder(brain)
    }
    
    // MARK: - Public
    // The one place the raw payload string re-enters the [String: Any] world —
    // both ops transactions (apply and dry-run) decode through here.
    func decodePayload(_ json: String) -> [String: Any]? {
        guard
            let data = json.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data),
            let payload = object as? [String: Any]
        else { return nil }
        
        return payload
    }
    
    // Catalog reads — the schema vocabulary the registry carries.
    func operationNames() -> [String] {
        registry.names
    }
    
    func operationSchema(_ name: String) -> OperationSchema? {
        registry[name]?.schema
    }
    
    /// The names the operations of a payload give, each an action its caller takes.
    func actions(of payload: [String: Any]) -> [String] {
        (payload["ops"] as? [[String: Any]] ?? []).compactMap { op in op["op"] as? String }
    }
    
    // Runs inside the caller's write scope — OperationsService provides the
    // cross-process write lock via `storage.write`.
    public func apply(
        _ db: StoreTransaction,
        _ payload: [String: Any],
        sessionId: SessionId? = nil,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) -> OperationsResult {
        let rationale = payload["rationale"] as? String ?? ""
        
        guard let opsRaw = payload["ops"] as? [[String: Any]], !opsRaw.isEmpty else {
            return OperationsResult(
                status: "rejected",
                opResults: [],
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
                opsRaw: opsRaw,
                sessionId: sessionId,
                rationale: rationale,
                now: now
            )
        } catch let conflict as SplitConflict {
            result = OperationsResult(
                status: "conflict",
                opResults: [],
                error: "split_note '\(conflict.fromId)' has \(conflict.unresolved.count) artifact(s) whose ownership across the new notes is a semantic call — re-issue with `routing` assigning each to children (to:[\"id\"]), copying (to:[\"a\",\"b\"]), or dropping (to:[]). Omitted artifacts are dropped; cooccur/reference are auto-handled.",
                rejectedIndex: nil,
                rationale: rationale,
                recoveryFailed: [],
                conflict: conflict
            )
        } catch {
            result = OperationsResult(
                status: "failed",
                opResults: [],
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
            result.degradedPasses.append("reminder")
        }
        
        return result
    }
    
    // The gated apply sequence — validate, snapshot, savepointed op run,
    // post-checks, and the capture event that records the outcome.
    private func applySequence(
        _ db: StoreTransaction,
        opsRaw: [[String: Any]],
        sessionId: SessionId?,
        rationale: String,
        now: Int
    ) throws -> OperationsResult {
        try LinkLearner(brain).learn(db, now: now)
        
        let applyContext = HandlerContext(sessionId: sessionId, now: now, brain: brain)
        
        if let (message, index) = try validate(
            opsRaw,
            db: db,
            sessionId: sessionId,
            now: now
        ) {
            try? RecordEventOperation(
                kind: .capture,
                payload: EventPayload([
                    "tx_status": "rejected",
                    "error": .string(message),
                    "rejected_index": index.map { index in .integer(index) },
                    "op_count": .integer(opsRaw.count)
                ]).json,
                sessionId: sessionId?.rawValue
            ).execute(db)
            
            return OperationsResult(
                status: "rejected",
                opResults: [],
                error: message,
                rejectedIndex: index,
                rationale: rationale,
                recoveryFailed: []
            )
        }
        
        let journal = brain.layout.journal
        let journalId = try journal.begin()
        var snapshots: [FileSnapshot] = []
        var results: [OperationOutcome] = []
        let eagerBefore = (try? CountEagerNotesOperation().execute(db)) ?? 0
        let applied: Result<Void, any Error>
        
        do {
            applied = try db.savepoint {
                for (index, op) in opsRaw.enumerated() {
                    do {
                        // Asked again, since what an operation meets is what those before it left.
                        for file in try registry[op["op"] as! String]!.touches(op, applyContext, db)
                        where !snapshots.contains(where: { snapshot in snapshot.file.path == file.path }) {
                            let snapshot = try FileSnapshot(of: file)
                            
                            try journal.record(snapshot, at: brain.layout.requireRelative(of: file))
                            snapshots.append(snapshot)
                        }
                        
                        if let message = try fileGate(op: op, context: applyContext, db: db) {
                            throw ApplyRollback.failed(index: index, message: "op[\(index)] \(op["op"] ?? ""): \(message)")
                        }
                        
                        results.append(try dispatchApply(op, context: applyContext, db: db))
                    } catch let rollback as ApplyRollback {
                        throw rollback
                    } catch let conflict as SplitConflict {
                        throw ApplyRollback.conflict(index: index, conflict)
                    } catch {
                        throw ApplyRollback.failed(index: index, message: "\(op["op"] as? String ?? "?"): \(error)")
                    }
                }
                
                let affected = snapshots.map(\.file)
                
                if let sectionError = checkSectionInvariants(affected: affected, ops: opsRaw, snapshots: snapshots) {
                    throw ApplyRollback.failed(index: nil, message: sectionError)
                }
                
                if let templateError = checkTemplateFrames(affected: affected, db: db) {
                    throw ApplyRollback.failed(index: nil, message: templateError)
                }
                
                if let capError = checkEagerCap(db: db, before: eagerBefore) {
                    throw ApplyRollback.failed(index: nil, message: capError)
                }
                
                try SetJournalIdOperation(id: journalId).execute(db)
            }
        } catch {
            applied = .failure(error)
        }
        
        if case let .failure(ApplyRollback.conflict(index, conflict)) = applied {
            let recovery = restore(snapshots)
            
            return OperationsResult(
                status: "conflict",
                opResults: [],
                error: "split_note '\(conflict.fromId)' has \(conflict.unresolved.count) artifact(s) whose ownership across the new notes is a semantic call — re-issue with `routing` assigning each to children (to:[\"id\"]), copying (to:[\"a\",\"b\"]), or dropping (to:[]). Omitted artifacts are dropped; cooccur/reference are auto-handled.",
                rejectedIndex: index,
                rationale: rationale,
                recoveryFailed: recovery,
                conflict: conflict
            )
        }
        
        if case let .failure(error) = applied {
            let (index, message) = if case let ApplyRollback.failed(index, message) = error {
                (index, message)
            } else {
                (nil as Int?, "savepoint failed: \(error)")
            }
            let recovery = restore(snapshots)
            var payload: [String: JSONValue?] = [
                "tx_status": "failed",
                "error": .string(message),
                "op_count": .integer(opsRaw.count),
                "recovery_failed": JSONValue(recovery)
            ]
            
            if let index { payload["failed_index"] = .integer(index) }
            
            try? RecordEventOperation(
                kind: .capture,
                payload: EventPayload(payload).json,
                sessionId: sessionId?.rawValue
            ).execute(db)
            
            return OperationsResult(
                status: "failed",
                opResults: results,
                error: message,
                rejectedIndex: index,
                rationale: rationale,
                recoveryFailed: recovery
            )
        }
        
        let opsSummary = results.map { result in
            JSONValue.object([
                "op": .string(result.op),
                "status": .string(result.status),
                "ids": JSONValue(result.ids)
            ])
        }
        
        try? RecordEventOperation(
            kind: .capture,
            payload: EventPayload([
                "tx_status": "ok",
                "op_count": .integer(opsRaw.count),
                "ops": .array(opsSummary)
            ]).json,
            sessionId: sessionId?.rawValue
        ).execute(db)
        
        var degradedPasses: [String] = []
        let touched = enrichmentTouchedNotes(opsRaw)
        
        if !touched.isEmpty {
            // Best-effort, but atomically so — a failed validation pass
            // rolls back whole. The pass name rides the result; the error
            // detail rides the trace event.
            if case .failure(let error)? =
                try? db.savepoint({
                    try TermValidator(keywords: keywords, tuning: enrichment).validate(db, noteIds: touched)
                }) {
                degradedPasses.append("term_validation")
                
                try? RecordEventOperation(
                    kind: .capture,
                    payload: EventPayload([
                        "tx_status": "degraded",
                        "pass": "term_validation",
                        "error": .string("\(error)")
                    ]).json,
                    sessionId: sessionId?.rawValue
                ).execute(db)
            }
        }
        
        return OperationsResult(
            status: "ok",
            opResults: results,
            error: "",
            rejectedIndex: nil,
            rationale: rationale,
            recoveryFailed: [],
            degradedPasses: degradedPasses
        )
}
    
    public func dryRun(_ db: StoreTransaction, _ payload: [String: Any], sessionId: SessionId? = nil) -> OperationsDryRunResult {
        guard let opsRaw = payload["ops"] as? [[String: Any]], !opsRaw.isEmpty else {
            return OperationsDryRunResult(
                status: "rejected",
                opCount: nil,
                error: "ops must be non-empty list",
                rejectedIndex: nil
            )
        }
        
        do {
            let result: (String?, Int?)? = try validate(opsRaw, db: db, sessionId: sessionId)
            
            if let (message, index) = result {
                return OperationsDryRunResult(
                    status: "rejected",
                    opCount: nil,
                    error: message,
                    rejectedIndex: index
                )
            }
            
            return OperationsDryRunResult(
                status: "ok",
                opCount: opsRaw.count,
                error: nil,
                rejectedIndex: nil
            )
        } catch let conflict as SplitConflict {
            return OperationsDryRunResult(
                status: "conflict",
                opCount: nil,
                error: "split_note '\(conflict.fromId)' needs routing for \(conflict.unresolved.count) ambiguous artifact(s)",
                rejectedIndex: nil
            )
        } catch {
            return OperationsDryRunResult(
                status: "rejected",
                opCount: nil,
                error: "\(error)",
                rejectedIndex: nil
            )
        }
    }
    
    // MARK: - Private
    private func enrichmentTouchedNotes(_ ops: [[String: Any]]) -> [String] {
        var touched = Set<String>()
        
        for op in ops {
            switch op["op"] as? String {
            case "add_retrieval_terms":
                if let noteId = op["id"] as? String, !noteId.isEmpty { touched.insert(noteId) }
            
            case "split_note":
                for child in (op["into"] as? [[String: Any]]) ?? [] {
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
    
    private func validate(
        _ ops: [[String: Any]],
        db: StoreTransaction,
        sessionId: SessionId? = nil,
        now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> (String, Int?)? {
        // Making the folder again would have the next reading take every note it had for away.
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: brain.layout.cortexRoot.path)
        } catch {
            return ("\(BrainLayoutError.unreadableFolder(path: "cortex", reason: error.localizedDescription))", nil)
        }
        
        var context = HandlerContext(sessionId: sessionId, now: now, brain: brain)
        
        for (index, op) in ops.enumerated() {
            guard let name = op["op"] as? String,
                let handler = registry[name]
            else {
                return ("op[\(index)] unknown: \(op["op"] ?? "nil")", index)
            }
            
            if let message = handler.schema.missingRequiredField(in: op) {
                return ("op[\(index)] \(name): \(message)", index)
            }
            
            if let field = handler.schema.mistypedText(in: op) {
                return ("op[\(index)] \(name): '\(field)' must be a string", index)
            }
            
            if let message = lockedGate(op: op, name: name, handler: handler, context: context) {
                return ("op[\(index)] \(name): \(message)", index)
            }
            
            if let message = try fileGate(op: op, context: context, db: db) {
                return ("op[\(index)] \(name): \(message)", index)
            }
            
            if let message = try handler.validate(op, context, db) {
                return ("op[\(index)] \(name): \(message)", index)
            }
            
            if let message = try bodyProjection.advance(
                op: op,
                name: name,
                handler: handler,
                context: &context,
                db: db
            ) {
                return ("op[\(index)] \(name): \(message)", index)
            }
            
            let effect = handler.effect(op)
            context.inFlightIds.formUnion(effect["creates"] ?? [])
            context.removedIds.subtract(effect["creates"] ?? [])
            context.invalidatedIds.formUnion(effect["invalidates"] ?? [])
            context.removedIds.formUnion(effect["removes"] ?? [])
            context.inFlightIds.subtract(effect["removes"] ?? [])
            
            if name == "create_note", (op["locked"] as? Bool) == true,
                let noteId = op["id"] as? String, !noteId.isEmpty {
                context.lockedInFlightIds.insert(noteId)
            }
        }
        
        return nil
    }
    
    /// Refuses a note that this request made locked. Its file is not there to say so yet.
    private func lockedGate(
        op: [String: Any],
        name: String,
        handler: any OperationHandling,
        context: HandlerContext
    ) -> String? {
        if handler.writesNotes, name != "create_note", !context.lockedInFlightIds.isEmpty {
            for noteId in handler.schema.mentionedNoteIds(in: op)
            where context.lockedInFlightIds.contains(noteId) {
                return "note is locked (human-only) — edit the file directly, not via ops: \(noteId)"
            }
        }
        
        return nil
    }
    
    /// Refuses a file that says it is its user's alone, one with a line that says nothing, which writing it again would
    /// lose, and one that is not where the operation needs it. Asked of the files as they are, since a user changes them
    /// by hand.
    private func fileGate(
        op: [String: Any],
        context: HandlerContext,
        db: StoreTransaction
    ) throws -> String? {
        guard let name = op["op"] as? String, let handler = registry[name] else { return nil }
        
        // A note can be ended without its file. Any other change of it is a change of the file.
        let ended = ["delete_note", "merge_notes"].contains(name) ? handler.effect(op)["removes"] ?? [] : []
        let files = try handler.touches(op, context, db)
            .sorted { lhs, rhs in lhs.path.utf8.lexicographicallyPrecedes(rhs.path.utf8) }
        
        for url in files {
            let reading: NoteReading?
            do {
                reading = try noteFile.readNoteIfPresent(at: url)
            } catch {
                return "\(error)"
            }
            
            if reading?.document.locked == true, let noteId = brain.layout.id(ofFile: url) {
                return "note is locked (human-only) — edit the file directly, not via ops: \(noteId)"
            }
            
            if let noteId = brain.layout.id(ofFile: url) {
                if brain.layout.isBelowLink(url) {
                    return "\(brain.layout.relativeFile(forId: noteId)) is below a folder that is a symbolic link, which no reading enters"
                }
                
                if reading == nil, !ended.contains(noteId), !context.removedIds.contains(noteId),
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
    
    /// Puts every file back as it was, the last written first. Returns those that could not be, which whoever made the
    /// request is told of, so the journal has nothing left to do.
    private func restore(_ snapshots: [FileSnapshot]) -> [String] {
        defer { try? brain.layout.journal.end() }
        
        return snapshots.reversed().compactMap { snapshot in
            do {
                try snapshot.restore()
                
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
        ops: [[String: Any]],
        snapshots: [FileSnapshot]
    ) -> String? {
        let formerIds = formerIds(ops)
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
            return "section invariant violated — " + violations.joined(separator: " | ")
        }
        
        return nil
    }
    
    /// The id each note that was given another one had before the request.
    private func formerIds(_ ops: [[String: Any]]) -> [String: String] {
        ops.reduce(into: [:]) { formerIds, op in
            guard op["op"] as? String == "migrate_note",
                let id = op["id"] as? String,
                let newId = op["new_id"] as? String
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
        
        // The id is the whole address, so the file name alone is only its last
        // label — reading it that way made every nested template's reverse
        // lookup miss, and miss silently, because a gate that finds nothing
        // looks exactly like a gate that found nothing wrong.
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
            
            let doc: FrontmatterDocument
            let body: String
            do {
                guard let read = try noteFile.readNoteIfPresent(at: path) else { continue }
                
                (doc, body) = (read.document, read.body)
            } catch {
                let noteId = brain.layout.id(ofFile: path) ?? path.lastPathComponent
                violations.append("\(noteId): unreadable, template frame unverifiable: \(error)")
                continue
            }
            
            guard let templateId = doc.template, !templateId.isEmpty else { continue }
            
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
            return "template frame violated — " + violations.joined(separator: " | ")
        }
        
        return nil
    }
    
    private func checkEagerCap(db: StoreTransaction, before: Int) -> String? {
        let cap = brain.config.getInt("eager.max_count", default: 20)
        let after = (try? CountEagerNotesOperation().execute(db)) ?? 0
        
        if after > cap && after > before {
            return "eager cap exceeded (\(after)/\(cap)) — use priority=lazy (eager is the per-session BOOT working set)"
        }
        
        return nil
    }
    
    private func dispatchApply(_ op: [String: Any], context: HandlerContext, db: StoreTransaction) throws -> OperationOutcome {
        let name = op["op"] as! String
        let handler = registry[name]!
        let raw = try handler.write(op, context, db)
        var paths: [String] = []
        
        if let rawPaths = raw["paths"] as? [Any] {
            paths = rawPaths.map { path in "\(path)" }
        }
        
        if let path = raw["path"] as? String, !path.isEmpty {
            paths.insert(path, at: 0)
        }
        
        let ids = (raw["ids"] as? [Any])?.compactMap { id in id as? String } ?? []
        
        return OperationOutcome(
            op: name,
            status: raw["status"] as? String ?? "ok",
            note: raw["note"] as? String ?? "",
            paths: paths,
            ids: ids
        )
    }
}
