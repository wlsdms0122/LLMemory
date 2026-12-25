//
//  MemoryHome+Service.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

@testable import LLMemory

extension MemoryHome {
    // MARK: - Public
    var container: Container { Container(storage: store, brain: brain, recordsUse: true) }
    
    // The container gives contracts, which do not have what runs inside an open scope.
    var retrievalService: RetrievalService { RetrievalService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor(), entities: PatternEntityHinter()) }
    
    var lintScanner: LintScanner { LintScanner(rules: LintRuleRegistry(), brain: brain) }
    
    var candidateDetector: CandidateDetector { CandidateDetector(brain: brain, keywords: FrequencyKeywordExtractor()) }
    
    var neighborFinder: NeighborFinder { NeighborFinder(keywords: FrequencyKeywordExtractor(), tuning: retrievalTuning, layout: brain.layout) }
    
    var retrievalTuning: RetrievalTuning { RetrievalTuning(brain.genes) }
    
    var plasticity: LinkPlasticity { LinkPlasticity(brain.genes) }
    
    var activationTuning: ActivationTuning { ActivationTuning(brain) }
    
    var genomeService: GenomeService {
        GenomeService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor(), entities: PatternEntityHinter())
    }
    
    var notesService: NotesService {
        NotesService(storage: store, brain: brain, retrieval: retrievalService)
    }
    
    var consolidateService: ConsolidateService {
        ConsolidateService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor())
    }
    
    var operationsEngine: OperationsEngine { OperationsEngine(lintRules: LintRuleRegistry(), keywords: FrequencyKeywordExtractor(), brain: brain) }
}
