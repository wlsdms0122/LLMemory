//
//  ApplyRollback.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Why an apply took back everything it had done.
enum ApplyRollback: Error {
    /// The request does not fit the brain. The index is of the operation at fault, and nil when it is what all of them
    /// would leave.
    case rejected(index: Int?, message: String)
    /// An operation that was not refused could not be carried out.
    case failed(index: Int, message: String)
    case conflict(index: Int, SplitConflict)
}
