# LLMEMORY-9: The record of retrievals

Status: accepted

## Summary

What LLMemory learns, it learns from what it was asked and what was read of its notes. This spec says what is kept of each such retrieval, for how long, what becomes of it when its notes change, and that whoever keeps the brain can read it back. It adds nothing to the answer of any other question.

## Motivation

A note is in its file, an index is worked out from the notes, and a rule of learning can be replaced. What was asked last month and was not kept cannot be had again from anywhere, so what the record leaves out decides what LLMemory can ever learn.

Suppose someone wants to know whether the words a note was looked for with should help to find it next time. That takes the question, the notes the answer showed, their places, and which of them was then opened. If the questions are gone after a month and what was opened stays without them, no brain ever holds more than a month to learn from, however long it is used. Or suppose a note is opened forty times. Whether it should be cut up depends on whether it was read whole or one part at a time, and a record that says only "opened" holds the same for both.

A caller sees its own questions and answers and nobody else's. A log that it keeps does not say that another caller has renamed a note since. Only LLMemory has all of it in one place, and one that gives the record back can change how it is stored without breaking whoever reads it.

## Rules

Times in this spec are whole seconds. One that is not is cut down to one, whether it is kept, asked from or compared.

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `record.retention_days` | K | 180 | 30 to 3650, whole | the days a retrieval is kept after the last event of its activity window |

Setting a parameter outside its range is refused.

### What is kept of a retrieval

The record holds every [retrieval that is an event](../LLMEMORY-1/SPEC.md#evidence-from-reading), in the order they were made. A retrieval whose caller asks for it not to be recorded leaves nothing here, nor does a reading that opens no note.

| Of every retrieval | What it is |
|---|---|
| `at` | when it was made |
| `session` | the session label it carried, or none |
| `kind` | `search`, `related`, `neighbors` or `read` |

| Of a question | What it is |
|---|---|
| `text` | what was asked, whole, for `search` and `related` |
| `expression` | whether that was given as [an expression of the index's own language](../LLMEMORY-3/SPEC.md#the-words-of-a-text) and not as a text |
| `conditions` | what else was asked of the answer, by the table below |
| `of` | the note whose neighbors were asked for, for `neighbors` |
| `shown` | the notes of the answer in its order. For `search` and `related` each is `matched`, `linked` when [a walk](../LLMEMORY-2/SPEC.md) gave it, or `vector` when it is there for neither. A neighbor has no such mark |

| Conditions of | What they are |
|---|---|
| a `search` | the most matches, the most linked notes beside them, the tags to have, the tags not to have, and whether [stale notes match](../LLMEMORY-3/SPEC.md#what-is-searched) |
| a `related` | the kind of link that [the walk](../LLMEMORY-2/SPEC.md) was held to, or none |
| a `neighbors` | the most neighbors |

A condition that the caller did not give is kept as what it was taken for.

| Of a `read` | What it is |
|---|---|
| `form` | `whole`, `parts`, `budget`, `contents` or `frame`: how much was asked for |
| `parts` | the headings asked for, as they were given, when the form is `parts` |
| `opened` | the notes opened, each once and where it was first asked for, with [how many words the opening gave](../LLMEMORY-8/SPEC.md#what-an-opening-gives) |

The text that an answer gave is not kept, nor what it held besides its notes, such as tags and entities, nor anything about the caller but its label.

**Note.** No spec decides which notes are there as `vector`. They are kept because they were shown, and may have been opened for it.

**Note.** What is kept is what LLMemory knows without being told. Something that a caller would have to report is kept only as well as callers report it.

**Note.** With the conditions a question can be asked again as it was. They also tell a question that nothing matched from one that asked for no notes or for tags that no matching note has.

### Which note is meant

Of each note the record keeps the id it had when the retrieval was made, and which note that was:

| Operation | What the record says of the note from then on |
|---|---|
| rename or move a to x | that it is x now |
| delete a, merge a into another, or split a when it keeps none of its text | that it has ended |
| a note is made, or given the id a, while a is [away](../LLMEMORY-1/SPEC.md#notes-that-are-away) | that the one that was away has ended |
| any other | what it said |

A note that was renamed and has ended since is said to have ended, with the last id it had. A note made later under the id of one that has ended is another note. A note that is away has not ended.

**Note.** The id at the time is what [holding a note back](../LLMEMORY-4/SPEC.md#what-is-given) goes by. Which note it was is what a link is learned for.

### How long it is kept

A retrieval is **past** once more than K has gone by since the last event of its activity window, so the retrievals of one window are past together. What is past is no part of the record, whether or not it has been removed, and stays past when K is changed. It may be removed once its window has given its evidence.

**Note.** When it is removed changes no answer, and that it is past changes none but that of the record itself ([proof](proof/PROOF.md#1-what-is-past-changes-no-other-answer)).

### Reading the record

The record is given to whoever asks for it from a time on: the retrievals made at that time or later, in their order, each with what the tables above say. Reading the record is not a retrieval and leaves nothing in it.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) says what a retrieval, an event and an activity window are. It learns links from which notes were opened in one window, and from nothing else here.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) and [LLMEMORY-3](../LLMEMORY-3/SPEC.md) say which notes of an answer came by a walk and which matched, and [LLMEMORY-6](../LLMEMORY-6/SPEC.md) what a neighbor is.
- [LLMEMORY-4](../LLMEMORY-4/SPEC.md) holds a note back by the ids that were opened within G. That a note was given is no retrieval, and is kept as LLMEMORY-4 needs it and not here.
- [LLMEMORY-7](../LLMEMORY-7/SPEC.md) orders an answer by the question before, which is within G too.
- [LLMEMORY-8](../LLMEMORY-8/SPEC.md) says how many words an opening gives. It adds them up as they come and does not go back to the record.

## Alternatives considered

- **Keeping only what is learned.** The strengths and the costs are enough for the rules that made them. Two records can leave both the same and differ under every other half-life ([proof](proof/PROOF.md#2-what-is-learned-does-not-hold-the-record)), so a better rule could not be tried on the use a brain has already seen.
- **Keeping the questions for less time than what was read.** What was read says little without what was asked. Two times for one thing also have to be kept in step.
- **Keeping the record for ever.** It grows with every question, and use that is years old says little of what is wanted now. K may be set to ten years by whoever wants it.
- **Writing the new id over the old one when a note is renamed.** What was opened under an id is a fact of its time, and a note that is held back is held back by it.
- **Keeping which model asked.** LLMemory does not know it, and callers would have to say so on every call.
- **Keeping whether a note was of use.** Nothing that LLMemory sees says so. What was opened after a question, and what was asked again, can be read from the record.
- **Leaving the record to whoever opens the database.** Then how it is stored would be a promise, and could not be changed for the better.

## Notes

**Note.** The place of each note in an answer is kept because a note near the front may be opened for being there. Without the places, nobody could tell that from its being the one that was wanted.

**Note.** A question may hold something private, and this keeps its text for K on the disk the brain is on. A caller that does not want that asks for it not to be recorded.

**Note.** Some things here have no case, since a case has no form for them. An implementation holds these by tests of its own:

- that a question given as an expression is kept as one, and that the conditions of a question are kept
- that a note a search shows beside its matches is kept as linked, and one that is there for neither as `vector`
- that what became past under a value a request set for a moment is past
- that times are cut down to whole seconds
