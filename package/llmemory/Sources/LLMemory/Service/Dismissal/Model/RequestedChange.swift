//
//  RequestedChange.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation

/// A change that a finding asks for. `mend` is the one that a warning alone asks for.
indirect enum RequestedChange: Hashable, Sendable {
    case divide
    case shorten
    case mend(Finding)
}
