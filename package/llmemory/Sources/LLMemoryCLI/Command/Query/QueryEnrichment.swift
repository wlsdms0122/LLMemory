//
//  QueryEnrichment.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct QueryEnrichment: AsyncParsableCommand {
    struct TermCount: Encodable {
        // MARK: - Property
        let kind, status: String
        let count: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct ProvenanceRow: Encodable {
        enum CodingKeys: String, CodingKey {
            case provenance
            case associationEdges = "assoc_edges"
        }
        
        // MARK: - Property
        let provenance: String
        let associationEdges: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct Output: Encodable {
        enum CodingKeys: String, CodingKey {
            case provenance
            case retrievalTerms = "retrieval_terms"
            case associationTotal = "assoc_total"
            case associationActive = "assoc_active"
            case associationDormant = "assoc_dormant"
        }
        
        // MARK: - Property
        let retrievalTerms: [TermCount]
        let associationTotal: Int
        let associationActive: Int
        let associationDormant: Int
        let provenance: [ProvenanceRow]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "enrichment",
        abstract: "Observe the semantic-enrichment layer's runtime state.",
        discussion: """
            Makes the enrichment design observable, not just declared, so a
            port to another system can verify it is alive at a glance.
            
            REPORTS
                retrieval terms   alias/cue counts by status. pending = awaiting
                                  validation; active = passed round-trip + IDF
                                  and indexed into notes_fts.enrich; rejected =
                                  filtered (reason in note_retrieval_terms).
                assoc edges       LLM-proposed semantic edges: total, active
                                  (joins a pair that weighs links.neighbor_floor
                                  or more, so it is followed), dormant (not
                                  followed: faded, or proposed with little
                                  confidence, and the two not read
                                  together since).
                provenance        how many assoc edges each producer proposed.
            
            EXAMPLES
                llmemory query enrichment --home brain.llmemory
                llmemory query enrichment --json --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var recording: RecordingOptions
    @OptionGroup var format: OutputFormat
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        let status = try await brain.query.enrichment()
        let output = Output(
            retrievalTerms: status.termCounts.map { term in
                TermCount(kind: term.kind, status: term.status, count: term.count)
            },
            associationTotal: status.associationTotal,
            associationActive: status.associationActive,
            associationDormant: status.associationDormant,
            provenance: status.provenanceStats.map { stat in
                ProvenanceRow(provenance: stat.provenance, associationEdges: stat.associationEdges)
            }
        )
        
        CommandOutput().render(output, json: format.json) { output in
            var blocks: [PlainBlock] = [.section("retrieval terms")]
            
            blocks.append(
                .table(
                    output.retrievalTerms.map { term in
                        [term.kind, term.status, String(term.count)]
                    },
                    headers: ["kind", "status", "count"]
                )
            )
            blocks.append(.section("assoc edges"))
            blocks.append(
                .keyValue([
                    ("total", String(output.associationTotal)),
                    ("active (>= floor)", String(output.associationActive)),
                    ("dormant (< floor)", String(output.associationDormant))
                ])
            )
            blocks.append(.section("provenance"))
            blocks.append(
                .table(
                    output.provenance.map { row in [row.provenance, String(row.associationEdges)] },
                    headers: ["provenance", "edges"]
                )
            )
            
            return blocks
        }
    }
    
    // MARK: - Private
}
