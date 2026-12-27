//
//  LLMemoryCLI.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/7/26.
//

import ArgumentParser
import Foundation
import LLMemory

@main
struct LLMemoryCLI: AsyncParsableCommand {
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "llmemory",
        abstract: "The memory of one agent, kept as notes.",
        discussion: """
            A brain is a folder, its bundle, such as `brain.llmemory`. `cortex/` holds
            the notes, a Markdown file each, and `data/memory.db` holds what is worked
            out from them and what is learned from their use. Every answer is computed;
            no language model takes part.
            
            A note's id is its place: `a.b.c` is `cortex/a/b/c.md`. What kind of
            knowledge a note is, its tags say.
            
            FIND, before starting on anything the brain may know about
                query related --input '{"text":"<what is at hand>"}'
                query search "<words>"
                    The notes a text brings to mind, or the ones that hold the words.
                    Read the summaries and open the notes that bear on the work.
                query get <id> ...
                    Read notes. For one long note, `--toc` lists its sections, and
                    `--section '<path>'` reads the one with a path from that list.
                query neighbors --id <id>
                    What is near a note: where to go on from there. Repeat until you
                    know enough.
                query list --priority eager
                    List notes, by `--priority`, `--tag`, `--field` and others.
                    `query tree` shows the branches there are.
            
            WRITE, always through an operation
                operations describe <op>
                    What an operation takes, with an example, and the notes to read
                    before using it. Of a note: create_note, delete_note, restore,
                    merge_notes, split_note, invalidate, migrate_note (its id) and
                    set_frontmatter (`fields`: title, summary, tags, priority). Of a
                    section: patch_section, rename_section and relocate_section.
                    `operations vocab` lists the rest.
                operations apply --input '{"ops":[...],"rationale":"..."}'
                    All of the operations or none of them.
                operations dry-run --input '{"ops":[...],"rationale":"..."}'
                    What `apply` would answer, with nothing changed.
                index build
                    After a file was edited by hand.
            
            LOOK AFTER
                query lint
                    An error is to be mended. A warning asks for a judgment, and
                    `dismiss_candidate` closes one that was judged fine.
                consolidate candidates --kind all
                    What may be worth merging, splitting, linking or shortening.
                    Its --help is the guide to judging each, and to one round of
                    looking after a brain.
                query retrievals --since <seconds since 1970>
                    What was asked of the brain and read of it, in order.
                consolidate integrate
                    Upkeep that changes no answer. Run it on a schedule.
            
            IN EVERY CALL
                --home <bundle>    Required, such as
                                   `llmemory query get tone --home brain.llmemory`
                --session-id <id>  Which calls belong together, or MEMORY_SESSION_ID.
                                   What a session asked just before helps order its next
                                   answer, and notes it reads together become linked.
            
            IN MOST, as each --help lists
                --json             One line of JSON for a program. Without it, text to read,
                                   a note to a line. `list`, `neighbors` and `get` give an
                                   array of notes, `search` one in `rows`, and `related`
                                   one each in `similar`, `linked` and `vector_linked`.
                --verbose          More fields, in either form.
                --no-record        Search or read without it counting as use.
            
                Input is given by `--input` or on standard input. Exit code 0 is done,
                2 is input that is not JSON, 64 is a command not of its form, and 1 is
                anything else that was refused or found wrong.
            
            BACK UP the bundle, not only `cortex/`. Learned links, retrieval terms and
            history are in `data/memory.db` alone, and `index build --rebuild` keeps
            them where deleting the file does not.
            
            `llmemory <subcommand> --help` says the rest.
            """,
        subcommands: [
            InitCommand.self,
            UpdateCommand.self,
            QueryCommand.self,
            OperationsCommand.self,
            IndexCommand.self,
            ConsolidateCommand.self,
            GenomeCommand.self
        ]
    )
    
    // MARK: - Initializer
    // MARK: - Lifecycle
    static func main() async {
        await main(CommandArguments(Array(CommandLine.arguments.dropFirst()), of: Self.self).values)
    }
    
    // MARK: - Public
    // MARK: - Private
}
