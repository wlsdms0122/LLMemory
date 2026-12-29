# The LLMemory specification

This is where what is decided about LLMemory is kept. Whatever is built or done for LLMemory follows it, and nothing that work does adds to it. Where a decision lands a cost on the work, or where it cannot be measured, the spec that makes the decision says so in a **Note.**, so whoever does the work next is told rather than left to find it.

**This describes LLMemory 0.1.0, before its first release.**

## What LLMemory is

LLMemory keeps what one agent knows as notes, and works out from the notes and from how they have been used which of them come to mind.

- **The notes are the knowledge.** What a note says is in its file and nowhere else. What LLMemory holds beside the files is worked out from them, and can be worked out again, or it is learned from use, tells when they changed or is what a caller decided of them, and cannot.
- **Every answer is computed.** The same notes, the same record of use, the same proposals, the same [dismissals](LLMEMORY-11/SPEC.md), the same parameters and the same time give the same answer. No language model takes part in an answer or in learning. A caller who [proposes a link](LLMEMORY-1/SPEC.md#proposals) may be one, and what that counts for is computed.
- **Structure follows use.** What LLMemory learns is a function of the record of use and of what its callers propose, and time takes away what use does not bear out. How often its upkeep runs is not use and changes nothing that is learned. What it is asked is use, and what that counts for is said where it counts. A change of the notes is another matter, and a reading of their files is one.
- **It offers and does not judge.** What a note should say, whether two notes belong together and what to do with a finding are its user's. LLMemory gives what is needed to decide and the next place to look.
- **It assumes no caller.** It is told where the notes are and nothing else about who calls it or why.

It leaves to its users the writing of notes and the choice of when to ask, and it leaves to whatever runs it the schedule of its upkeep.

## How the specification works

The specification is a record of decisions, kept as specs. A spec is not rewritten once it is decided. When what it decides has to change, a new spec replaces it, and the old one stays where it was: what held before is still there to read, it is plain that it no longer holds, and the spec that replaced it says what holds instead. So the specification is also the project's history, and it can be read in the order things were decided.

A spec belongs to a series. A series is a folder that holds a `TEMPLATE.md`, and the template gives the series' prefix, the fields a spec's head may write and the sections every spec holds. `spec/` is a series itself when it holds a template, and each folder in it that holds one is a series too. Beside its series, `spec/` holds this page and the review in [`review/`](review/README.md), and nothing else.

A spec is a folder `<PREFIX>-N/` in its series: its `SPEC.md`, and beside it, in folders, the resources only that spec needs, such as the cases that measure it. What the project uses everywhere, its tools and its code, is not a spec's to hold. `<PREFIX>-N` is the spec's key and names it across the specification. N is the next number free in the series when the spec is drafted, it is never used again, and it says nothing else about the spec.

A `SPEC.md` opens with `# <PREFIX>-N:` and its title, then the fields its template declares, in the template's order. Status is always written:

- **`draft`**: proposed, not decided. It is changed freely and nothing is held to it. A draft that is not accepted is deleted.
- **`accepted`**: decided. A draft is accepted when it meets [the acceptance criteria](review/CRITERIA.md), which a review checks one by one.

Every `SPEC.md` holds every section of its template, in order, and a section with nothing to say is left empty.

**How a rule is written.** A rule gives a form whole, the way a drawing gives a part's dimensions and not only its material. What a name, a spelling, a field or a layout may be is a grammar or a table, and the prose beside it says what each part means. A rule says what a thing is. It is not written against the one input that raised it: that input is a case, and why the form is what it is goes in a **Note.**

**What a sentence claims.** A spec is read by whoever will hold work to it, so each sentence shows what it is: something the work must do, the reason for it, or what the reason rests on. What LLMemory decided is stated as certain, because deciding made it so. What LLMemory learned and did not decide, by measuring, by observing something it does not control, by being told, is stated with the certainty it has and no more, with enough of where it came from that a reader can judge how far it reaches. Nothing that was only observed stands where a requirement belongs. A number in a requirement is one the work meets on every machine, so what the machine decides, how long a thing takes or how much memory it holds, is not written as one: a requirement on cost says how the cost grows, a reason that rests on cost gives it against another way's, as a ratio, and what was read off one machine is kept outside the spec.

**Supplement or supersede.** An accepted spec is supplemented in place while what it decides stays as it was: its prose made clearer, its resources added to or corrected. Where it has cases, that means every case keeps its answer. A change to what it decides is not a supplement. It is a new spec that replaces the old one whole and says so on the line after its status, `Supersedes: <KEY>, <KEY>`, naming specs of any series. Nothing replaces part of a spec. A spec is superseded when an accepted spec names it under `Supersedes`, and when that spec is accepted, the superseded one says so on its own head, `Superseded-By: <KEY>`, so whoever opens it sees at once that it no longer holds. Its text is not touched. The two always agree: a spec writes `Superseded-By` exactly when accepted specs name it under `Supersedes`, and names each of them once. Until LLMemory's first release, an accepted spec is changed in place even when what it decides moves, and deleted when nothing it decides holds any more. Its number stays used.

**Release.** When LLMemory is released, each spec accepted since the release before says on its head which release it entered, `Release: <release>`, so whoever opens it sees when its rules began to hold. The line is written when the release is cut, and a draft has none. The repository's tags stay the record of what each release held, and a spec stopped holding at the `Release` of the spec that superseded it.

A draft makes the changes it needs in accepted specs beside it, before it is reviewed: a supplement in place, and a spec whose decision moves named under its `Supersedes`. The review reads the draft with those changes.

LLMemory as it stands is every accepted spec that no accepted spec supersedes, the live set. Which specs those are is worked out from the heads and never written down. The specification is kept the way spec-series keeps one, and its tools check and write what this page decides without judgement.

Links come first ([LLMEMORY-1](LLMEMORY-1/SPEC.md)), since what comes to mind is worked out over them. Then what several notes lead to over their links ([LLMEMORY-2](LLMEMORY-2/SPEC.md)), and which notes a text starts from ([LLMEMORY-3](LLMEMORY-3/SPEC.md)). What comes to mind without being asked for, by what is being done, is next ([LLMEMORY-4](LLMEMORY-4/SPEC.md)). All of them begin from what a note says, and how a file says it follows ([LLMEMORY-5](LLMEMORY-5/SPEC.md)). Then which notes are near one note, by its words, its entities and its links together ([LLMEMORY-6](LLMEMORY-6/SPEC.md)). What the notes that were opened gave back to be read says which of them cost the most ([LLMEMORY-8](LLMEMORY-8/SPEC.md)). Then what is kept of every question and every reading, for whatever may be learned from it later ([LLMEMORY-9](LLMEMORY-9/SPEC.md)). Then when a note was made and when what it says last changed ([LLMEMORY-10](LLMEMORY-10/SPEC.md)). Last, for how long it holds that a note was looked at and is to stay as it is ([LLMEMORY-11](LLMEMORY-11/SPEC.md)).

## Conformance

A spec may be measured. Where its rules can be checked, its cases hold them, and whether the work conforms is a fact a run prints and never a judgement. Where they cannot be checked, the review judges the spec by its text alone.

**must / must not** are requirements. **refuses** means the implementation raises an error naming what was wrong and produces nothing else of what was asked: no partial result, no best guess. What comes beside an answer without being asked for ([LLMEMORY-4](LLMEMORY-4/SPEC.md)) comes beside a refusal too.

**Note.** A paragraph opening with **Note.** is not a requirement. It says what a rule is for, what an implementation is likely to get wrong, or what the rule would cost written another way. It may give the evidence a rule rests on, with the conditions it was gathered under. Removing every one of them removes nothing the work is held to, and no case measures one.

The cases are the rules written as data. A case has a name, a note saying which rule it measures and how, an input, and what is expected of it: an answer, or a refusal at a stage. One case breaks one rule, and its note says which. A runner reads each case, gives its input to the implementation, and compares what comes back with what is expected. An implementation that pins a version of this specification conforms to it when it passes the cases of every live spec at that version.

What a spec says follows from its rules, such as that something never happens or does not matter, is proven from them in `proof/PROOF.md` beside its `SPEC.md`. A proof names what it assumes and ends with what is not proven. A case shows one input and a proof covers them all, so a claim about every input has a proof, and a case where an implementation could break it.

The `LLMEMORY` series is measured. A spec's cases are JSON files in `cases/` beside its `SPEC.md`, one case a file, named by the file. A case has these fields:

| Field | What it is |
|---|---|
| `note` | which rule it measures, and how |
| `parameters` | the parameters it changes from their defaults before anything happens |
| `notes` | the notes there are, each with `id`, `title`, `summary` and `text`, and with `tags`, `terms`, its cues, `entities`, and `governs`, the actions it names, when it has any. Without this field there is a note for each id the case names, but for one that is first named as what an operation makes. Its title is `title`, its summary `summary`, its one tag `flow`, and its text is the lines `## A`, `first part of <id>`, `## B`, `second part of <id>`, `## C` and `rest of <id>` |
| `events` | what is done, in order |
| `expect` | what is asked, and the answer |

An event and an expectation have `at`, the seconds from the start of the case. An event has one of these:

| Event | What is done |
|---|---|
| `read`, `show` | the notes are opened by id, or shown in the answer to a search, under the label `session` when it is given. With `recorded` false the caller asks for it not to be recorded. A `read` opens the notes whole, or its one note by the parts that `sections` lists, by as many words as `budget`, by its contents when `contents` is true, or by its frame as a template when `frame` is |
| `ask`, `relate` | the text is searched for, or asked for what it is related to, under the label `session` when it is given. With `recorded` false the caller asks for it not to be recorded |
| `near` | the neighbors of this note are asked for, under the label `session` when it is given. With `recorded` false the caller asks for it not to be recorded |
| `propose` | a proposal for the pair, with `confidence` and `provenance` when given |
| `withdraw` | the proposals of this provenance are withdrawn |
| `assert` | a link of `kind` is made from the first note to the second. A `reference` is made by the first note's text, and a `sibling` is put there as a split would have left it |
| `rename` | the note is renamed to `into` |
| `merge` | the note is merged into `into`, whose text then cites nothing |
| `split` | the note is split into the notes of `into`, and keeps some of its text when `keep` is true. Each note made takes the next section of the text. What is left stays with the note that was split when `keep` is true, and otherwise goes to the last note made. `give` says to which of them its `assoc` link with another note goes |
| `delete` | the note is deleted, and the caller insists when `insist` is true |
| `stale`, `eager`, `lazy` | the note is marked stale, for the `reason` when it is given, or given the priority |
| `govern` | the note's list of the actions it governs is set to `actions` |
| `parameters` | the parameters are set |
| `upkeep` | upkeep runs |
| `write` | the file at this path from the brain's home is made to hold `content`, or the bytes that `base64` gives, by hand. Its time is that of the event, or `written` when that is given |
| `remove` | the file or folder at this path is taken away by hand. A `write` puts one back |
| `reading` | the notes are read from their files, all of them when it is true, and otherwise those at the paths it lists. `faults` are the faults it must name, each a path and a line, and `strays` the paths of the strays |
| `set` | the note's front matter is set to `fields` |
| `dismiss` | the finding `finding` is dismissed of this note, or of what a finding about no note is about, for the `reason` when it is given. `message` is a part of what a warning says, where a note has several of its code. `flags` are the flags the answer must name, in order, each with its `kind` and `reason` |
| `flag` | the note is flagged with `kind` for the `reason` |
| `rebuild` | the index is built anew from the files, when true |

An event with `refused` true is one that must be refused, and changes no note, link or parameter. An event that changes notes is an operation, and may have `session`, the label it carries, and `given`, the notes given with its answer. A `read` of a note that is not there opens the others it names. The operation is `set_frontmatter` for `govern`, `set`, `eager` and `lazy`, `migrate_note` for `rename`, `merge_notes` for `merge`, `split_note` for `split`, `delete_note` for `delete`, `invalidate` for `stale`, `dismiss_candidate` for `dismiss` and `flag` for `flag`. An expectation is one of these:

| Asked | Answer |
|---|---|
| `pair` | `weight`: what the two notes are to each other |
| `from`, `hops`, and `limit` and `kind` when given | `answer`: the notes a walk from those notes finds, each with its `activation`. `limit` is 10 when not given |
| `text`, and `limit` when given | `matches`: the notes the text matches. `limit` is 10 when not given |
| `related` | `matches` and `answer`: what the text is related to |
| `take`, with `session` when given | `given`: the notes given when operations of these names are applied under the label. Each operation gives its name alone, so all are refused. What is given here counts as given for the expectations after it |
| `governs` | `governing`: the notes that govern the action, asked for by its name, or `refused` true when the question must be refused |
| `known`, always true | `notes`: the ids of all the notes there are |
| `note` | `says`: what the note is known to say, for each key given, `null` being that it says nothing there, or says what a note without the field has, such as `priority: lazy`. Names of a list may be in any order |
| `open` | `says`: what the note says when it is opened, its text under `text`, or `refused` true when there is no such note |
| `near`, and `limit` when given | `neighbors`: the notes near this one, each with its `score`, or `refused` true when the question must be refused. `limit` is 10 when not given |
| `linked`, with `limit` and `count` | `matches` and `answer`: a search for the text that asks for `limit` matches and `count` linked notes beside them |
| `dated`, a note | `created` and `edited`: when it was made and when it was last edited, seconds from the start of the case. `created` may be left out |
| nothing but `limit`, when given | `costs`: the costliest notes in order, each with its `words_per_day`, its `words_per_opening` and its `share`. `limit` is 20 when not given |
| `record`, the seconds from the start of the case | `retrievals`: what the record holds from then on, each with the fields that [LLMEMORY-9](LLMEMORY-9/SPEC.md#what-is-kept-of-a-retrieval) gives it. `conditions` are left out and `expression` is `true` or `false` |
| `about`, a note or what a finding about no note is about, with `of`, names of findings | `offered`: which of those findings are offered, or errors raised, by name, and of each what it tells of dismissals, with the fields that [LLMEMORY-11](LLMEMORY-11/SPEC.md#what-is-offered) gives them and `dismissed_at` counted from the start of the case. When `closed` is true, which of the warnings are raised and not offered |
| nothing at all | `oversized`: every note that is oversized, by id |

In a retrieval of the record, `at` counts from the start of the case, `shown` lists each note as `note` with `by`, which is `matched` or `linked` and which a neighbor has not, and `opened` lists each as `note` with its `words`. `of` is the id the note had then. A note whose id is another now, or was another at last, has that as `now`, and one that has ended has `ended` true. `session` is left out where there was no label, and so is a field that a retrieval of its kind or form does not have. A list that it has is there also when it is empty.

An expectation that asks about a text or a note is not recorded.

A number is met when it is within 1e-9 of the one expected.

LLMemory refuses as soon as what it was given is seen to be wrong: an operation before anything is written, so that nothing of what it asked for is kept, and a question before it is answered. What a file holds is not given by anyone who could be told, and is [never refused](LLMEMORY-5/SPEC.md#what-is-not-of-its-form).
