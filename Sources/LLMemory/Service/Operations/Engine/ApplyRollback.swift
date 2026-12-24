//
//  ApplyRollback.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Why an apply took back everything it had done.
enum ApplyRollback: Error {
    /// An operation was refused as things stood when its turn came.
    case rejected(index: Int, message: String)
    /// The index is of the operation at fault, and nil when the whole plan broke an invariant.
    case failed(index: Int?, message: String)
    case conflict(index: Int, SplitConflict)
}
