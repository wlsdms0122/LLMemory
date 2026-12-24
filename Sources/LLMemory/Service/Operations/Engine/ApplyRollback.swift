//
//  ApplyRollback.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Why an apply took back everything it had done.
enum ApplyRollback: Error {
    /// The index is of the operation at fault, and nil when the whole plan broke an invariant.
    case failed(index: Int?, message: String)
    case conflict(index: Int, SplitConflict)
}
