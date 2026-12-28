//
//  Seeding.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// Plants the seed notes a release ships, each at its own id. `seed: true` in the frontmatter marks a seeded copy,
/// which may be rewritten. An unmarked, differing note at a seed id is a conflict that blocks all writes unless `force`
/// is set. Marked notes whose id is no longer shipped are moved to cortex/.trash/, not destroyed.
public struct Seeding: Sendable {
    public struct Result: Sendable {
        // MARK: - Property
        public var planted: [String] = []
        public var refreshed: [String] = []
        public var unchanged: [String] = []
        // Ids this release no longer ships, whose marked copy was moved to cortex/.trash/.
        public var retired: [String] = []
        // Ids that `--force` took from an unmarked note. That note is in cortex/.trash/, so it can be restored.
        public var replaced: [String] = []
        // Seed ids whose address is held by a note that does not claim to hold a
        // seeded copy. Non-empty means nothing was written.
        public var conflicts: [String] = []
        public var errors: [String] = []
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    private enum Claimant {
        case absent
        case identical
        /// Marked `seed: true` but not identical to the shipped copy, so it may be rewritten.
        case ours
        /// Someone else's note sitting at an address this release wants.
        case foreign
        case unreadable(String)
    }
    
    // MARK: - Property
    private let layout: BrainLayout
    
    private let noteFile = NoteFile()
    
    private let trash: Trash
    
    // MARK: - Initializer
    init(layout: BrainLayout) {
        self.layout = layout
        trash = Trash(layout: layout)
    }
    
    // MARK: - Public
    /// `seeded` lists the ids the catalog records as seeded copies. Each file is still checked before it is moved,
    /// because the catalog is only as fresh as the last index. Do not give `seeded` or `now` a default. An omitted
    /// `seeded` silently stops retirement, and a zero `now` puts a false timestamp on a trashed note.
    public func plant(force: Bool, seeded: [String], now: Int, db: BootstrapScope) -> Result {
        var result = Result()
        
        // Every seed's address is read once, and every branch below decides from
        // that one reading. Looking twice invites the file to change in between
        // and the two answers to disagree.
        let claimants = Seed.notes.map { seed in (seed: seed, claimant: claimant(of: seed)) }
        
        // Surveyed before anything is written, so a conflict on the last seed
        // does not leave the ones before it already replaced. All or nothing is
        // also what makes the report actionable: the ids listed are exactly the
        // ids to deal with, not whatever was left after a partial run.
        if !force {
            result.conflicts = claimants
                .filter { entry in
                    if case .foreign = entry.claimant { return true }
                    
                    return false
                }
                .map { entry in entry.seed.id }
            
            if !result.conflicts.isEmpty { return result }
        }
        
        for (seed, claimant) in claimants {
            let canonical = layout.file(forId: seed.id)
            
            switch claimant {
            case .identical:
                result.unchanged.append(seed.id)
                continue
            
            case let .unreadable(reason):
                // An unreadable file must not be treated as a differing one. Overwriting it would destroy whatever it
                // holds.
                result.errors.append("\(seed.id): present but unreadable, left alone (\(reason))")
                continue
            
            case .absent, .ours, .foreign:
                break
            }
            
            do {
                // The unmarked note must reach the trash before the seed is written over its address. It is filed with
                // `trash` and not removed through `db`: the id still resolves, so notes citing it must not be flagged.
                if case .foreign = claimant {
                    try trash.file(
                        canonical,
                        reason: "replaced by the shipped seed at this id",
                        now: now
                    )
                }
                
                try FileManager.default.createDirectory(
                    at: canonical.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try layout.writer.write(seed.markdown, to: canonical)
                
                // Classify only after the write succeeds, because these lists say what the address holds now.
                // `refreshed` is separate so that a run which overwrites an edited copy names it.
                if case .absent = claimant {
                    result.planted.append(seed.id)
                } else if case .foreign = claimant {
                    result.replaced.append(seed.id)
                } else {
                    result.refreshed.append(seed.id)
                }
            } catch {
                result.errors.append("\(seed.id): \(error)")
            }
        }
        
        let shipped = Set(Seed.notes.map { note in note.id })
        
        for id in seeded.sorted() where !shipped.contains(id) {
            let file = layout.file(forId: id)
            
            // Confirmed against the file, not taken from the row: what is there
            // now may no longer be the copy the catalog remembers.
            guard let reading = try? noteFile.requireNote(at: file), reading.document.seed else { continue }
            
            do {
                try db.removeNote(
                    id: id,
                    file: file,
                    flagReason: "retired \(id): no longer shipped",
                    trashReason: "no longer shipped by this release",
                    now: now
                )
                result.retired.append(id)
            } catch {
                result.errors.append("\(id): \(error)")
            }
        }
        
        return result
    }
    
    // MARK: - Private
    private func claimant(of seed: Seed.Note) -> Claimant {
        let canonical = layout.file(forId: seed.id)
        
        do {
            guard try noteFile.isPresent(at: canonical) else { return .absent }
            
            if try noteFile.contents(of: canonical) == Data(seed.markdown.utf8) { return .identical }
            
            return try noteFile.requireNote(at: canonical).document.seed ? .ours : .foreign
        } catch {
            return .unreadable("\(error)")
        }
    }
}
