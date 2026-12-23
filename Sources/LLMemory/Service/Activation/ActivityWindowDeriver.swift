//
//  ActivityWindowDeriver.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Groups retrieval events into activity windows. An event joins the last window of its session when the silence
/// between them is short enough, and opens a new one otherwise. A watermark keeps each event to one derivation.
struct ActivityWindowDeriver: Sendable {
    // MARK: - Property
    private static let watermarkKey = "activation.derive_watermark"
    
    let windowGapSec: Int
    
    // MARK: - Initializer
    // MARK: - Public
    @discardableResult
    func derive(_ db: StoreTransaction) throws -> ActivityDerivation {
        let watermark = Int(try FetchConfigValueOperation(key: Self.watermarkKey, default: "0").execute(db)) ?? 0
        let rows = try FetchEventsOperation(kind: .retrieval, afterId: watermark).execute(db)
        
        guard let last = rows.last else { return ActivityDerivation() }
        
        var derivation = ActivityDerivation()
        var touched = Set<Int>()
        
        for event in rows.compactMap(RetrievalEvent.init) {
            let windowId = try openWindow(db, at: event.ts, label: event.sessionId?.rawValue)
            
            try ExtendActivityWindowOperation(id: windowId, ts: event.ts).execute(db)
            try recordHits(db, event: event, windowId: windowId)
            
            touched.insert(windowId)
            derivation.eventsConsumed += 1
            derivation.hitsRecorded += event.surfacedIds.count
        }
        
        try SetConfigValueOperation(key: Self.watermarkKey, value: "\(last.id)").execute(db)
        
        derivation.windowsTouched = touched.count
        
        return derivation
    }
    
    // MARK: - Private
    private func openWindow(_ db: StoreTransaction, at ts: Int, label: String?) throws -> Int {
        if let window = try FetchLatestActivityWindowOperation(label: label).execute(db),
            ts - window.endedAt <= windowGapSec {
            return window.id
        }
        
        return try InsertActivityWindowOperation(startedAt: ts, label: label).execute(db)
    }
    
    private func recordHits(_ db: StoreTransaction, event: RetrievalEvent, windowId: Int) throws {
        for (ids, kind) in [(event.hitIds, SurfaceKind.hit), (event.expandIds, .expand)] {
            for id in ids {
                try InsertRetrievalHitOperation(
                    windowId: windowId,
                    noteId: id,
                    surfacedAt: event.ts,
                    command: event.command ?? "unknown",
                    kind: kind
                )
                    .execute(db)
            }
        }
    }
}
