//
//  SplitNoteHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct SplitNoteHandler: OperationHandling {
    // MARK: - Property
    let writesNotes = true
    let schema = OperationSchema(
        summary: "split a note into ≥2 children by section paths; routes the source's links/aliases/meta across new ids",
        fields: [
            .required("from_id", role: .noteId, "source note id"),
            .required("into", role: .childSpecs, "list (≥2) of child specs: each requires {id, title, tags, summary, sections}; optional {priority, source, content_prefix}"),
            .optional("remainder", ##"{"keep": bool} — if true and remainder is non-empty, keep src note with leftover sections; default false (delete src)"##),
            .optional("routing", ##"list resolving a split conflict — each {type:"link"|"term", <identity>, to:[child ids]}. identity: link→{kind,neighbor}, term→{term}. to=["a"] assign, ["a","b"] copy, []=drop; omitted artifacts drop. cooccur/reference are auto-handled. A source-deleting split with unrouted assoc/lineage links or active aliases returns a `conflict` listing them."##)
        ],
        example: ###"{"op":"split_note","from_id":"persona.big-note","into":[{"id":"persona.big-note.a","title":"A","tags":["persona"],"summary":"...","sections":["## A"]},{"id":"persona.big-note.b","title":"B","tags":["persona"],"summary":"...","sections":["## B"]}]}"###
    )
    
    private let composer = NoteComposer()
    private let noteExistence = NoteExistence()
    private let sourceInput = NoteSourceInput()
    
    private let sectionEdit = SectionEdit()
    
    private let frontmatter = Frontmatter()
    private let noteFile = NoteFile()
    private let noteIndexer = NoteIndexer()
    
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let fromId = op["from_id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(fromId, context: context, db: db) {
            return rejection
        }
        
        guard let into = op["into"] as? [[String: Any]], into.count >= 2 else {
            return "into must be a list of at least 2 child specs"
        }
        
        var newIds = Set<String>()
        var normalized: [[String: Any]] = into
        var allPaths: [SectionEdit.SectionPath] = []
        
        for index in 0..<into.count {
            let child = into[index]
            
            for field in ["id", "title", "tags", "summary", "sections"] {
                if child[field] == nil {
                    return "into[\(index)] missing/empty field: \(field)"
                }
                
                if let value = child[field] as? String, value.isEmpty {
                    return "into[\(index)] missing/empty field: \(field)"
                }
            }
            
            let childId = child["id"] as! String
            
            guard NoteAddress.isID(childId) else { return "into[\(index)] invalid id: \(childId)" }
            
            if childId == fromId {
                return "into[\(index)] is the note that is split: \(childId) (to leave part of it there, set remainder.keep)"
            }
            
            if try noteExistence.isTaken(childId, context: context, db: db) {
                return "into[\(index)] id collision: \(childId)"
            }
            
            if newIds.contains(childId) { return "into[\(index)] duplicate id: \(childId)" }
            
            newIds.insert(childId)
            
            guard let tags = child["tags"] as? [Any], !tags.isEmpty else {
                return "into[\(index)] tags must be non-empty list"
            }
            
            guard let sections = child["sections"] as? [Any], !sections.isEmpty else {
                return "into[\(index)] sections must be non-empty list"
            }
            
            if let rejection = sourceInput.sourceInputError(child["source"]) {
                return "into[\(index)] \(rejection)"
            }
            
            do {
                _ = try frontmatter.dump(childDocument(child))
            } catch {
                return "into[\(index)] \(error)"
            }
            
            var normalizedSections: [String] = []
            
            for rawSection in sections {
                var section = (rawSection as? String ?? "")
                    .trimmingCharacters(in: .whitespaces)
                
                if !section.isEmpty && !section.hasPrefix("#") {
                    section = "## \(section)"
                }
                
                let parsed: SectionEdit.SectionPath
                do {
                    parsed = try sectionEdit.parsePath(section)
                } catch {
                    return "into[\(index)] invalid section path '\(section)': \(error)"
                }
                
                allPaths.append(parsed)
                normalizedSections.append(section)
            }
            
            normalized[index]["sections"] = normalizedSections
        }
        
        if let srcPath = try context.brain.notePath(db, fromId),
            let srcBody = try noteFile.readNoteIfPresent(at: srcPath)?.body {
            do {
                _ = try sectionEdit.resolveDisjoint(srcBody, paths: allPaths)
            } catch {
                return "into sections do not form a valid split of '\(fromId)': \(error)"
            }
        }
        
        let routing = parseRouting(op)
        
        for (_, targets) in routing {
            for target in targets where !newIds.contains(target) {
                return "routing target '\(target)' is not one of the new children"
            }
        }
        
        let keepSrc = (op["remainder"] as? [String: Any])?["keep"] as? Bool ?? false
        
        if !keepSrc {
            let uncovered = try uncoveredRouteArtifacts(db, context, fromId: fromId, routing: routing)
            
            if !uncovered.isEmpty {
                throw SplitConflict(fromId: fromId, unresolved: uncovered)
            }
        }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let fromId = op["from_id"] as! String
        
        guard let srcPath = try context.brain.notePath(db, fromId),
            FileManager.default.fileExists(atPath: srcPath.path)
        else {
            throw OperationError.noteFileMissing(op: "split_note", id: fromId)
        }
        
        let (srcDoc, srcBody) = try noteFile.parse(at: srcPath)
        let plasticity = LinkPlasticity(context.brain.genes)
        let links = try LinkReader(plasticity: plasticity).links(db, touching: [fromId], includingAway: true, at: context.now)
        let routing = parseRouting(op)
        let srcTerms = try FetchRetrievalTermsOperation(status: .active, noteIds: [fromId]).execute(db)
        var written: [URL] = []
        var newIds: [String] = []
        let now = context.now
        var remaining = srcBody
        let intoChildren = (op["into"] as? [[String: Any]]) ?? []
        var childTexts: [String] = []
        
        for child in intoChildren {
            let rawSections = (child["sections"] as? [Any])?
                .compactMap { section in section as? String } ?? []
            let normalizedSections = rawSections.map { section -> String in
                let trimmed = section.trimmingCharacters(in: .whitespaces)
                
                return (trimmed.hasPrefix("#") || trimmed.isEmpty) ? trimmed : "## \(trimmed)"
            }
            let sectionPaths = try normalizedSections.map { section in
                try sectionEdit.parsePath(section)
            }
            let (extracted, rest) = try sectionEdit.extract(remaining, paths: sectionPaths)
            remaining = rest
            childTexts.append(extracted)
        }
        
        let keepRemainder = ((op["remainder"] as? [String: Any])?["keep"] as? Bool) ?? false
        let sourceSurvives = keepRemainder
            && !remaining.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        
        if keepRemainder && !sourceSurvives {
            let uncovered = try uncoveredRouteArtifacts(db, context, fromId: fromId, routing: routing)
            
            if !uncovered.isEmpty {
                throw SplitConflict(fromId: fromId, unresolved: uncovered)
            }
        }
        
        for (child, text) in zip(intoChildren, childTexts) {
            let childId = child["id"] as! String
            let childPath = context.brain.layout.file(forId: childId)
            
            try FileManager.default.createDirectory(
                at: childPath.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            
            var childDoc = try childDocument(child)
            childDoc.tags = try composer.canonicalTags(db, childDoc.tags)
            childDoc.source = child["source"] != nil
                ? try sourceInput.finalizeSource(child["source"])
                : srcDoc.source
            childDoc.governs = sourceSurvives ? [] : srcDoc.governs
            
            let prefix = (child["content_prefix"] as? String).map { prefix in
                composer.wholeText(prefix) + "\n"
            } ?? ""
            let content = prefix + text
            
            try (frontmatter.dump(childDoc) + content).write(
                to: childPath,
                atomically: true,
                encoding: .utf8
            )
            try DeleteNoteIdentityOperation(nid: childId).execute(db)
            try noteIndexer.reindex(db, context.brain, file: childPath)
            try InheritSourceObservationOperation(from: fromId, to: childId).execute(db)
            try StampNoteLifecycleOperation(noteId: childId, now: now, isNew: true).execute(db)
            
            written.append(childPath)
            newIds.append(childId)
        }
        
        // Before the note goes, since what it cost goes with it.
        try ReadingLedger(context.brain)
            .divide(db, of: fromId, among: sourceSurvives ? newIds + [fromId] : newIds, at: now)
        
        if sourceSurvives {
            try (frontmatter.dump(srcDoc) + remaining).write(
                to: srcPath,
                atomically: true,
                encoding: .utf8
            )
            try noteIndexer.reindex(db, context.brain, file: srcPath)
            try StampNoteLifecycleOperation(noteId: fromId, now: now, isNew: false).execute(db)
        } else {
            _ = try FlagInboundReferrersOperation(
                targetId: fromId,
                reason: "split into \(newIds.joined(separator: ", "))",
                now: now
            ).execute(db)
            try DeleteNoteIdentityOperation(nid: fromId).execute(db)
            try Trash(layout: context.brain.layout).file(
                srcPath,
                reason: "split into \(newIds.joined(separator: ", "))",
                now: now
            )
        }
        
        try divide(
            db,
            links,
            of: fromId,
            among: sourceSurvives ? newIds + [fromId] : newIds,
            routing: routing,
            plasticity: plasticity,
            now: now
        )
        try LinkSiblingsOperation(
            ids: sourceSurvives ? newIds + [fromId] : newIds,
            now: now
        ).execute(db)
        
        if !sourceSurvives {
            for row in srcTerms {
                let kind = row.kind
                let term = row.term
                let provenance = row.provenance
                
                guard let targets = routing[routingKey(
                    type: "term",
                    kind: nil,
                    neighbor: nil,
                    term: term
                )] else {
                    continue
                }
                
                for noteId in targets {
                    try InsertPendingTermIfAbsentOperation(
                        noteId: noteId,
                        kind: kind,
                        term: term,
                        provenance: provenance,
                        now: now
                    ).execute(db)
                }
            }
            
            try DeleteNoteLinksOperation(noteId: fromId).execute(db)
        }
        
        return [
            "status": "ok",
            "paths": written.map { path in path.path },
            "ids": newIds,
            "note": "split \(fromId) -> \(newIds.count) children"
        ]
    }
    
    func effect(_ op: [String: Any]) -> [String: [String]] {
        let into = (op["into"] as? [[String: Any]]) ?? []
        let newIds = into.compactMap { child in child["id"] as? String }
        let keep = ((op["remainder"] as? [String: Any])?["keep"] as? Bool) ?? false
        let fromId = op["from_id"] as? String ?? ""
        var effects: [String: [String]] = ["creates": newIds]
        
        if !keep && !newIds.contains(fromId) {
            effects["removes"] = [fromId]
        }
        
        return effects
    }
    
    func touches(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        var paths: [URL] = []
        
        if let fromId = op["from_id"] as? String, let src = try context.brain.notePath(db, fromId) {
            paths.append(src)
            
            if let trashPath = Trash(layout: context.brain.layout).destination(of: src) { paths.append(trashPath) }
        }
        
        for child in (op["into"] as? [[String: Any]]) ?? [] {
            if let childId = child["id"] as? String {
                paths.append(context.brain.layout.file(forId: childId))
            }
        }
        
        return paths
    }
    
    // MARK: - Private
    /// The front matter a child is given by the operation.
    private func childDocument(_ child: [String: Any]) throws -> FrontmatterDocument {
        var document = FrontmatterDocument()
        
        try composer.mergeFields(
            &document,
            child.filter { entry in ["title", "summary", "tags", "priority"].contains(entry.key) }
        )
        
        return document
    }
    
    /// Hands the links of the note that was split to the notes that now hold its text. A learned strength is divided
    /// among them, unless the author said where it goes.
    private func divide(
        _ db: StoreTransaction,
        _ links: [WeighedLink],
        of fromId: String,
        among noteIds: [String],
        routing: [String: [String]],
        plasticity: LinkPlasticity,
        now: Int
    ) throws {
        let writer = LinkWriter(plasticity: plasticity)
        let share = 1 / Double(noteIds.count)
        
        for weighed in links {
            let link = weighed.link
            let isOutbound = link.src == fromId
            let other = isOutbound ? link.dst : link.src
            let targets: [String]
            let givenShare: Double
            
            // A kind this build does not know is divided like a learned one, which neither rebuilds it nor loses it.
            switch LinkKind(rawValue: link.kind).map(SplitPolicy.init) ?? .autoRedistribute {
            case .rebuild, .drop:
                continue
            
            case .route, .routeRevalidate:
                let routed = routing[routingKey(type: "link", kind: link.kind, neighbor: other, term: nil)]
                targets = routed ?? noteIds
                givenShare = routed == nil ? share : 1
            
            case .autoRedistribute:
                targets = noteIds
                givenShare = share
            
            case .autoCopy:
                targets = noteIds
                givenShare = 1
            }
            
            // Taken away first, so what the surviving note keeps is its share and not its share on top of the whole.
            if weighed.strength != nil {
                try DeleteLinkOperation(src: link.src, dst: link.dst, kind: link.kind).execute(db)
            }
            for noteId in targets {
                try writer.give(
                    db,
                    weighed,
                    share: givenShare,
                    src: isOutbound ? noteId : other,
                    dst: isOutbound ? other : noteId,
                    at: now
                )
            }
        }
    }
    
    private func routingKey(
        type: String,
        kind: String?,
        neighbor: String?,
        term: String?
    ) -> String {
        switch type {
        case "link":
            return "link\u{1}\(kind ?? "")\u{1}\(neighbor ?? "")"
        
        case "term":
            return "term\u{1}\(term ?? "")"
        
        default:
            return "?\u{1}\(type)"
        }
    }
    
    private func routeArtifactKey(_ artifact: RouteArtifact) -> String {
        routingKey(
            type: artifact.type,
            kind: artifact.kind,
            neighbor: artifact.neighbor,
            term: artifact.term
        )
    }
    
    private func parseRouting(_ op: [String: Any]) -> [String: [String]] {
        var map: [String: [String]] = [:]
        
        for entry in (op["routing"] as? [[String: Any]]) ?? [] {
            let type = entry["type"] as? String ?? ""
            let targets = (entry["to"] as? [Any])?.compactMap { target in target as? String } ?? []
            
            map[routingKey(
                type: type,
                kind: entry["kind"] as? String,
                neighbor: entry["neighbor"] as? String,
                term: entry["term"] as? String
            )] = targets
        }
        
        return map
    }
    
    private func uncoveredRouteArtifacts(
        _ db: StoreTransaction,
        _ context: HandlerContext,
        fromId: String,
        routing: [String: [String]]
    ) throws -> [RouteArtifact] {
        try SplitRouter(links: LinkReader(plasticity: LinkPlasticity(context.brain.genes)))
            .artifacts(db, of: fromId, at: context.now)
            .filter { artifact in
            routing[routeArtifactKey(artifact)] == nil
        }
    }
}
