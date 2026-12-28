//
//  StoreOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation
import SQLiteKit
import Storage

/// A reusable bundle of queries over an open transaction. An operation carries no commit boundary. The store opens one
/// around it when it runs alone and lends its own when it is composed into a larger operation.
public protocol StoreOperation: DBOperation where Transaction == Database { }
