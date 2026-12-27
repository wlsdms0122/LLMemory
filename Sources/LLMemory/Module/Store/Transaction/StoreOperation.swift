//
//  StoreOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation
import SQLiteKit
import Storage

/// An operation is the DB module's vocabulary — a reusable bundle of queries
/// over an open transaction.
///
/// Pinning the transaction is the whole refinement: a conformer declares `execute` and nothing else. What the
/// operation does not carry is a commit boundary — the store opens one around
/// it when it runs alone, and lends its own when the operation is composed
/// into a larger one.
public protocol StoreOperation: DBOperation where Transaction == Database { }
