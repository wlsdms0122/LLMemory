//
//  HandlerRegistry.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Every op name this build accepts, bound to its handler. The table is built per instance because `dismiss_candidate`
/// must see live lint findings before it records a keep-decision. Which lint rules run is decided at wiring time, so
/// `lint` is passed in here.
struct HandlerRegistry: Sendable {
    // MARK: - Property
    let handlers: [String: any OperationHandling]
    
    var names: [String] { handlers.keys.sorted() }
    
    // MARK: - Initializer
    init(lint: any LintScanning) {
        handlers = [
            "create_note": CreateNoteHandler(),
            "patch_section": PatchSectionHandler(),
            "set_frontmatter": SetFrontmatterHandler(),
            "rename_section": RenameSectionHandler(),
            "flag": FlagHandler(),
            "resolve_flag": ResolveFlagHandler(),
            "dismiss_candidate": DismissCandidateHandler(lint: lint),
            "set_gene": SetGeneHandler(),
            "invalidate": InvalidateHandler(),
            "revalidate": RevalidateHandler(),
            "rebase_source": RebaseSourceHandler(),
            "restore": RestoreHandler(),
            "delete_note": DeleteNoteHandler(),
            "migrate_note": MigrateNoteHandler(),
            "rename_tag": RenameTagHandler(),
            "relocate_section": RelocateSectionHandler(),
            "split_note": SplitNoteHandler(),
            "merge_notes": MergeNotesHandler(),
            "add_retrieval_terms": AddRetrievalTermsHandler(),
            "propose_link": ProposeLinkHandler(),
            "link_lineage": LinkLineageHandler(),
            "purge_enrichment": PurgeEnrichmentHandler()
        ]
    }
    
    // MARK: - Public
    subscript(name: String) -> (any OperationHandling)? { handlers[name] }
    
    // MARK: - Private
}
