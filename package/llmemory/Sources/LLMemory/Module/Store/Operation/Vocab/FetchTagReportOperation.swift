//
//  FetchTagReportOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchTagReportOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (Int, Int)
    let lowFrequency: Int
    let limit: Int
    
    // MARK: - Initializer
    init(lowFrequency: Int = 1, limit: Int = 40) {
        self.lowFrequency = lowFrequency
        self.limit = limit
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> ConsolidateTagReport {
        let rows = try Row.fetchAll(
            db,
            sql: "SELECT tag, COUNT(*) c FROM tags GROUP BY tag ORDER BY c ASC, tag"
        )
        let all: [(String, Int)] = rows.map { row in (row["tag"] as String, row["c"] as Int) }
        let rare = all
            .filter { entry in entry.1 <= lowFrequency }
            .prefix(limit)
            .map { entry in TagCount(tag: entry.0, count: entry.1) }
        
        return ConsolidateTagReport(rare: Array(rare))
    }
    
    // MARK: - Private
}
