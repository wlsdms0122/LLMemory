# LLMemory

The memory of one agent, kept as notes. The notes are Markdown files, and `llmemory` works out from them, and from how they have been used, which of them come to mind. Every answer is computed: no language model takes part.

A brain is one folder, its bundle, named such as `brain.llmemory`:

```
brain.llmemory/
  cortex/          the notes, a Markdown file each: a/b/c.md is the note a.b.c
  data/memory.db   the index, and what is learned from use
```

## Use

```
$ llmemory init --home brain.llmemory
$ llmemory operations apply --home brain.llmemory --input '{"ops":[{"op":"create_note",
    "id":"env.build-lock","title":"One build at a time","tags":["env"],
    "summary":"Builds share the machine, so take the lock first",
    "content":"Run a build through the lock."}],"rationale":"learned today"}'
$ llmemory query related --home brain.llmemory --input '{"text":"start a build"}'
$ llmemory query get env.build-lock --home brain.llmemory
```

`llmemory --help` is the guide, and an agent that keeps its memory here reads it when it starts. `llmemory <subcommand> --help` and `llmemory operations describe <op>` say the rest. [Integration](document/INTEGRATION.md) is how to give an agent a brain, and what LLMemory decides, and why, is in [the specification](spec/README.md).

## Build

Run once after cloning, and again after editing `document/cortex/`:

```
tool/set-up.sh
```

It writes the notes under `document/cortex/`, which every new brain starts with, into `Sources/LLMemory/Resource/`. The package does not compile without them.

```
swift build
swift test
tool/lint-sql.py     what the SQL has to keep to
tool/deploy.sh       a release build, at build/llmemory
```

The binary is one file and needs nothing beside it.

## Layout

```
Sources/LLMemory/      Feature, Service and Module, each using only what is below it
Sources/LLMemoryCLI/   the command line
Tests/                 unit tests, the specification's cases, and tests that run the binary
spec/                  the specification, LLMEMORY-N
document/cortex/       the notes a brain starts with, laid out as in cortex/
document/forge/        upkeep that needs judgment, as forge workflows
document/*.md          giving an agent a brain, and moving one made before 0.1.0
tool/                  set-up, checks, deployment, migration
```

Dependencies: swift-argument-parser, Yams, Storage, and Accelerate for the vectors.
