# Maintenance with forge

llmemory's own upkeep, `consolidate integrate`, takes no judgment. Deciding what to merge, what is still true and what to link does, and that is an agent's work. These workflows give it to one, and forge, a daemon that runs agents, can run them on a schedule.

Each one has a concern of its own and leaves the others' alone, and its prompt says where the line is:

| Workflow | Looks at | Does |
|----------|----------|------|
| `consolidate` | what lies between notes | merges, splits and promotes, answers the flags on notes, looks after which notes are eager |
| `cleaner` | the inside of a note | mends what no longer holds, compares with a source that changed, divides a note about several things |
| `enrich` | links and retrieval terms | links notes close in meaning and adds the words a search would use, never editing a body |

`enrich` may run often, for it runs out of pairs to link. `cleaner` runs regularly, and `consolidate` more seldom.

## Set up

1. Copy the files into forge's working directory. The workflows ask for the prompts at this place:

   ```
   workflow/*.yaml   anywhere in it, such as llmemory/
   prompt/*.md       prompt/llmemory/
   ```

2. `llmemory` has to be on the `PATH` of the forge daemon.

3. Run one. `home` is the absolute path of the brain, and `model` is `claude:opus` unless it is given:

   ```
   forge workflow dispatch llmemory/enrich.yaml --inputs '{"home":"/path/to/brain.llmemory"}'
   ```

`forge schedule --help` says how to put it on a schedule.

## What to keep when changing them

- **One concern to a workflow.** `cleaner` does not merge and `enrich` does not edit, so that they do not undo each other.
- **The limits on a run** in the cleaner's prompt. An agent that may write needs a bound on what one run can take away.
- **A command that fails stops the run.** An empty value in its place would read as if nothing were wrong.
- **Every change goes through `operations apply`,** where llmemory checks it.
