//
//  TemplateDriftRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct TemplateDriftRule: NoteDBLintRule {
    // MARK: - Property
    let code = "template-drift"
    let severity = LintSeverity.warn
    
    private let template = Template()
    
    private let frames = TemplateFrames()
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ db: StoreTransaction, _ brain: BrainContext, note: NoteLintInput) throws -> [LintFinding] {
        guard let templateId = note.frontmatter.template, !templateId.isEmpty else { return [] }
        
        guard let frame = try frames.frame(db, brain, templateId: templateId) else {
            return [.init("template note '\(templateId)' not found, so the frame cannot be validated")]
        }
        
        if let violation = template.validate(documentBody: note.body, frame: frame) {
            return [.init("body diverges from template '\(templateId)' frame: \(violation)")]
        }
        
        return []
    }
    
    // MARK: - Private
}
