//
//  TermRejection.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Why a proposed retrieval term is refused, as stored in `reject_reason`.
enum TermRejection: String, Sendable {
    case malformed
    case common = "idf_common"
    case unreachable = "roundtrip_fail"
}
