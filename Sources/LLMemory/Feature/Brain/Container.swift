//
//  Container.swift
//  LLMemory
//
//  Created by JSilver on 8/10/26.
//

import Foundation

/// The single wiring point for services. Inject cross-service collaborators here rather than reaching for a sibling
/// through a global. Properties are typed as `any XServiceable` contracts, so a collaborator can be swapped or faked
/// without changing call sites.
struct Container: Sendable {
    // MARK: - Property
    let retrieval: any RetrievalServiceable
    let notes: any NotesServiceable
    let stats: any StatsServiceable
    let lint: any LintServiceable
    let enrichment: any EnrichmentServiceable
    let consolidate: any ConsolidateServiceable
    let index: any IndexServiceable
    let genome: any GenomeServiceable
    let operations: any OperationsServiceable
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext, recordsUse: Bool) {
        let storage = LearnedStore(storage: storage, brain: brain)
        // The keyword and entity strategies are chosen once, here, and the same instances are passed to whatever needs
        // them. Swap a strategy here so that its consumers do not diverge.
        let keywords: any KeywordExtracting = FrequencyKeywordExtractor()
        let entities: any EntityHinting = PatternEntityHinter()
        let retrieval = RetrievalService(
            storage: storage,
            brain: brain,
            keywords: keywords,
            entities: entities,
            recordsUse: recordsUse
        )
        let genome = GenomeService(storage: storage, brain: brain, keywords: keywords, entities: entities)
        let lintRules = LintRuleRegistry()
        let scanner = LintScanner(rules: lintRules, brain: brain)
        let lint = LintService(storage: storage, brain: brain, scanner: scanner)
        
        self.retrieval = retrieval
        self.notes = NotesService(storage: storage, brain: brain, retrieval: retrieval)
        self.stats = StatsService(storage: storage, brain: brain)
        self.lint = lint
        self.enrichment = EnrichmentService(storage: storage, brain: brain)
        self.consolidate = ConsolidateService(storage: storage, brain: brain, keywords: keywords)
        self.index = IndexService(storage: storage, brain: brain, keywords: keywords)
        self.genome = genome
        self.operations = OperationsService(
            storage: storage,
            engine: OperationsEngine(lintRules: lintRules, keywords: keywords, brain: brain),
            reminder: ActionReminder(brain)
        )
    }
    
    // MARK: - Public
    // MARK: - Private
}
