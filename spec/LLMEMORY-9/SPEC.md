# LLMEMORY-9: The record of use

Status: draft

## Summary

What LLMemory learns, it learns from what it was asked and what was read of its notes. This spec says what is kept of each such retrieval, for how long, what becomes of it when its notes change, and that whoever keeps the brain can read it back. It adds nothing to an answer.

## Motivation

Everything else a brain holds can be made again or mended. A note is in its file, an index is worked out from the notes, and a rule of learning can be replaced. What was asked last month and was not kept cannot be had again from anywhere, so what the record leaves out decides what LLMemory can ever learn.

Suppose someone wants to know whether the words a note was looked for with should help to find it next time. That takes the question, the notes the answer showed, their places, and which of them was then opened. If the questions are gone after a month and what was opened stays without them, no brain ever holds more than a month to learn from, however long it is used. Or suppose a note is opened forty times. Whether it should be cut up depends on whether it was read whole or one part at a time, and a record that says only "opened" holds the same for both.

Only LLMemory sees both the question and its answer. A caller may keep a log of its own, but every caller keeps another, and one that is read back through LLMemory lets the way it is stored change without breaking whoever reads it.

## Rules

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `record.retention_days` | K | 180 | 30 to 3650, whole | the days a retrieval is kept after its activity window has ended |

Setting a parameter outside its range is refused.

### What is kept of a retrieval

The record holds every [retrieval that is an event](../LLMEMORY-1/SPEC.md#evidence-from-reading), in the order they were made. A retrieval whose caller asks for it not to be recorded leaves nothing here, nor does a reading that opens no note.

| Of every retrieval | What it is |
|---|---|
| `at` | when it was made, cut down to whole seconds |
| `session` | the session label it carried, or none |
| `kind` | `search`, `related`, `neighbors` or `read` |

| Of a question | What it is |
|---|---|
| `text` | the whole text that was asked, for `search` and `related` |
| `of` | the note whose neighbors were asked for, for `neighbors` |
| `shown` | the notes of the answer in its order, each `matched`, or `linked` when it came by a link |

| Of a `read` | What it is |
|---|---|
| `opened` | the notes opened, in the order they were asked for, once each |
| `form` | `whole`, `parts`, `budget`, `contents` or `frame`: how much of them was asked for |
| `parts` | the headings asked for, as they were given, when the form is `parts` |
| `words` | of each note, [how many words the opening gave](../LLMEMORY-8/SPEC.md#what-an-opening-gives) |

The text that an answer gave is not kept, nor is anything about the caller but its label.

**Note.** A question that nothing matched is kept with nothing shown. It is the only trace of what was looked for and is not there.

**Note.** What is kept is what LLMemory knows without being told. Something that a caller would have to report is kept only as well as callers report it.

### How long it is kept

A retrieval is **past** once more than K has gone by since the last event of its activity window, so the retrievals of one window are past together. One that is past is no part of the record, whether or not it has been removed. It may be removed once its window has given its evidence.

**Note.** Neither what is past nor its removal changes an answer or what is learned ([proof](proof/PROOF.md#1-what-is-past-changes-no-answer)).

**Note.** When K is made greater, what had been removed does not come back.

### Notes that change

| Operation | What the record says of the note from then on |
|---|---|
| rename or move a to x | x, wherever it said a and meant this note |
| delete a, merge a into another, or split a when it keeps none of its text | a, and that it has ended |
| any other | what it said |

A note made later under the id of one that has ended is another note. A note that is [away](../LLMEMORY-1/SPEC.md#notes-that-are-away) has not ended.

### Reading the record

The record is given to whoever asks for it from a time on: the retrievals made at that time or later, in their order, each with what the tables above say and, of each note, whether it has ended. Reading the record is not a retrieval and leaves nothing in it.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) says what a retrieval, an event and an activity window are. It learns links from which notes were opened in one window, and from nothing else here.
- [LLMEMORY-4](../LLMEMORY-4/SPEC.md) holds a note back by what was opened within G.
- [LLMEMORY-7](../LLMEMORY-7/SPEC.md) orders an answer by the question before, which is within G too.
- [LLMEMORY-8](../LLMEMORY-8/SPEC.md) says how many words an opening gives. It adds them up as they come and does not go back to the record.

## Alternatives considered

- **Keeping only what is learned.** The strengths and the costs are enough for the rules that made them and for no other. Two records can leave the same strengths and differ under any other half-life ([proof](proof/PROOF.md#2-strengths-do-not-hold-the-record)), so a better rule could not be tried on the use a brain has already seen.
- **Keeping the questions for less time than what was read.** What was read says little without what was asked. Two times for one thing also have to be kept in step.
- **Keeping the record for ever.** It grows with every question, and use that is years old says little of what is wanted now. K may be set to ten years by whoever wants it.
- **Keeping which model asked.** LLMemory does not know it, and callers would have to say so on every call.
- **Keeping whether a note was of use.** Nothing that LLMemory sees says so. What was opened after a question, and what was asked again, can be read from the record.
- **Leaving the record to whoever opens the database.** Then how it is stored would be a promise, and could not be changed for the better.

## Notes

**Note.** The place of each note in an answer is kept because a note near the front may be opened for being there. Without the places, nobody could tell that from its being the one that was wanted.

**Note.** A question may hold something private, and this keeps its text for K on the disk the brain is on. A caller that does not want that asks for it not to be recorded.
