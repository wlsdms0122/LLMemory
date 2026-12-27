# Integration

How to install llmemory and give an agent a brain. This is for the person who sets it up. The agent's own guide is `llmemory --help`.

## 1. Install the binary

```
tool/set-up.sh
tool/deploy.sh       a release build, at build/llmemory
```

`build/llmemory` is one file and needs nothing beside it. Put it anywhere, on the `PATH` or in the project's own `bin/`. Where it is means nothing to it: every call names the brain with `--home`.

## 2. Make a brain

```
llmemory init --home brain.llmemory
llmemory query stats --home brain.llmemory
```

The folder is the brain's bundle, and the name is yours. `init` makes `cortex/` for the notes and `data/memory.db` for the index and what is learned, and plants the notes this binary ships with. Running it again keeps what is there.

Back up the bundle, not only `cortex/`. What the brain learned from use is in `data/memory.db` alone.

## 3. Wire it into the agent

A brain works when it is the only memory the agent has. Four things have to hold, whatever the harness:

1. **The guide at the start.** A session runs `llmemory --help` once and knows how to find and write.
2. **The standing notes at the start.** `llmemory query list --priority eager --home brain.llmemory`, and then `query get` on the ids it gives.
3. **Finding before work.** The agent asks the brain before it starts a task, with `query related`, `query get` and `query neighbors`, and not only when it is stuck.
4. **Everything worth keeping goes to the brain.** It is written with `operations apply`, and the harness's own memory is pointed away, so that knowledge does not live in two places.

Give each conversation its own name, with `--session-id` or `MEMORY_SESSION_ID`. The order of an answer takes in what the same session asked just before, and the notes it reads together become linked.

Write these where the harness reads its instructions at the start of every session: `CLAUDE.md`, `AGENTS.md`, a system prompt or a skill.

```markdown
## Memory

All memory is in `brain.llmemory`, reached with `llmemory`. At the start of a session run `llmemory --help`, list the eager notes (`query list --priority eager`) and read them (`query get`). Before a task, look for what the brain knows about it (`query related`). Write what is worth keeping with `operations apply`, and keep no knowledge in this file.
```

### Claude Code

Claude Code keeps a memory of its own, a `MEMORY.md` for each project with notes beside it, and writes to it unasked. Let the agent read what is there and write what is still worth keeping into the brain, and then leave only this in `MEMORY.md`:

```markdown
All memory of this project is in `brain.llmemory`, reached with `llmemory`. Write nothing here.
```

## 4. Look after it

`llmemory consolidate integrate --home brain.llmemory` changes no answer and can run on a schedule by itself.

What needs judgment, such as merging notes or mending one that no longer holds, is an agent's work, and `llmemory consolidate candidates --help` is its guide. Ask for a round now and then, in a conversation or from whatever runs your agents on a schedule. An agent that can run `llmemory` needs no more than this:

```
Look after the brain in brain.llmemory for one round. Run `llmemory consolidate candidates --help` and do as it says. Then say which knowledge changed and how, and what you left and why.
```

## 5. Update the binary

Put the new binary in place of the old one and run it once on each brain:

```
llmemory update --home brain.llmemory
```

It carries the database forward and restates the notes the binary ships with. Notes written here are left alone. If one of them holds the id of a shipped note, nothing is planted and the ids are listed.

A brain made before 0.1.0 is moved as [`MIGRATION.md`](MIGRATION.md) says.
