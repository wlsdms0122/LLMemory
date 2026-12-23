//
//  StoreReadOperationTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 10/12/26.
//

import Testing
import Storage
@testable import LLMemory

// Declaring the refinement has to be enough to answer `readOnly`, because
// nothing else in the package says it: no read operation states the value, and
// the store routes on nothing else. The protocol that declares `readOnly` also
// defaults it to false, so a refinement that forgets to override it leaves
// every read taking the write fence. It reads correctly while it does, so only
// a test about the flag itself notices.
//
// Each spelling is checked because the store reaches the value through a
// generic parameter, which is where a type-level reading would have been lost.
@Suite("StoreReadOperation Tests")
struct StoreReadOperationTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a read operation answers readOnly on its own type")
    func readOnlyIsAnsweredDirectly() {
        #expect(CountEagerNotesOperation().readOnly)
    }

    @Test("a read operation keeps answering readOnly through a generic parameter")
    func readOnlySurvivesAGenericParameter() {
        func run<T: StoreOperation>(_ operation: T) -> Bool { operation.readOnly }

        #expect(run(CountEagerNotesOperation()))
    }

    @Test("a read operation keeps answering readOnly as an existential")
    func readOnlySurvivesAnExistential() {
        let operation: any DBOperation = CountEagerNotesOperation()

        #expect(operation.readOnly)
    }

    @Test("an operation that does not declare the refinement writes")
    func anUndeclaredOperationWrites() {
        #expect(!RecordEventOperation(kind: .consolidation, payload: EventPayload([:]), ts: 0).readOnly)
    }

    // MARK: - Private
}
