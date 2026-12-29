# LLMEMORY-8: What reading a note costs

Status: accepted

## Summary

A note is opened to be read, and what an opening gives back has to be read by whoever opened it. This spec keeps, of each note, how many words its openings gave back, fading with time as the evidence for a link does. From that it tells which notes cost the most to read, and which are too long for the way they are read.

## Motivation

LLMemory is to give what is needed by reading as little as possible. What it costs is the words it gives back, and only LLMemory knows them: a file says how long a note is, and not whether it is ever opened, nor how much of it is.

Suppose upkeep looks for notes to shorten by their length. A note of 40,000 words that is always read one section at a time comes first, and cutting it saves nothing. A note of 1,200 words that is read whole at the start of every piece of work is never named, and it costs more than any other. Whoever keeps the notes cannot tell the two apart from their files.

## Rules

### What an opening gives

A note is opened by [a retrieval that is an event](../LLMEMORY-1/SPEC.md#evidence-from-reading) and reads notes by id. How many words it gives of each is told from what of the note's text the answer holds:

| What is asked for | What it gives of the note |
|---|---|
| the note | the words of its text |
| some of its parts, by their headings | the words of each part asked for, its heading and the parts under it among them. A part asked for twice, or inside another that is asked for, is given again |
| as much as a number of words allows | the words of what the answer holds of its text |
| its contents, or the frame of a template | none |

A part is what stands from a [heading](../LLMEMORY-3/SPEC.md#what-is-searched) to the next one with as many `#` or fewer, or to the end of the text. What stands before the first heading is in none. A word is counted here as it is written, and not as LLMEMORY-3 looks for it: it is a run of characters that are not white space, as long as it can be, and white space is every character that has the property White_Space in Unicode. A note asked for twice in one retrieval is opened once and gives the words of both.

**Note.** What the front matter says and how an answer is laid out are not counted. They are about as long for every note.

### The cost of a note

Let the openings of a note n by a time t that gave at least one word be at times t₁, t₂, …, and give W₁, W₂, … words. Let h be the parameter [`links.half_life_days`](../LLMEMORY-1/SPEC.md#parameters). Then

```
C(n) = Σ Wᵢ · 2^(-(t - tᵢ) / h)        the words
O(n) = Σ      2^(-(t - tᵢ) / h)        the openings
```

An opening that gave none has no part in either. When h is changed, both are worked out at the time of the change by what h was, and from then on by what it is. The priority of a note, whether it is stale and the session label have no part in them.

| | |
|---|---|
| words a day | `C(n) · ln 2 / h`, h in days |
| words an opening | `C(n) / O(n)` |
| share | `C(n)` over the sum of C over every note there is |

The costliest notes are those of which C is greater than 0, ordered by the greater C, and between equals by the id that comes first by code point. An answer of at most k is the first k.

**Note.** A caller may dismiss a note that is among them, as one that is long for a reason. For how long that holds is in [LLMEMORY-11](../LLMEMORY-11/SPEC.md).

**Note.** A note that gives the same words every day comes to give that many words a day by this count, as long as h stays what it is ([proof](proof/PROOF.md#3-words-a-day-are-words-a-day)).

**Note.** While nothing is opened and there are the same notes, the order stays as it is, whatever h is and even when it is changed ([proof](proof/PROOF.md#4-time-alone-changes-no-order)).

### A note too long for how it is read

Let L be how many words a brain takes for too many at once, 2,000 when nothing else is said. A note is **oversized** when its text has at least L words and it gives at least L words an opening, rounded to the nearest number of nine decimal places, a half going up. A note of which O is 0 is not oversized, nor is one that is [locked or follows a template](../LLMEMORY-5/SPEC.md#what-a-file-holds), whose form is not for upkeep to change.

**Note.** When a note is oversized, some opening of it, or of a note whose cost came to it by a merge or a split, did give L words or more. A note of which no such opening gave as many is not oversized, however long it is ([proof](proof/PROOF.md#5-an-oversized-note-was-read-so)). One that has been made shorter than L is not from then on.

### Notes that change

| Operation | What becomes of C and O |
|---|---|
| a note is made | both are 0 |
| rename or move a to x | they go with it |
| merge a into b | those of a are added to those of b |
| split a into n notes | they are divided equally among the notes that hold the text now |
| delete a | they go |

A note that is [away](../LLMEMORY-1/SPEC.md#notes-that-are-away) is no note, so it is not among the costliest and no share counts it. Its C and O are kept as what was learned of it is, and an operation that ends it does to them what this table says.

**Note.** LLMemory cannot tell which part of a text was wanted, so a split gives each note as much. What is wrong in that halves with everything else.

**Note.** A change of a note's text changes neither C nor O. They say what was given and not what will be.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) says which retrievals are events, gives h, and says when a note is away. C and O fade as the strength of a learned link does and have no floor, since there is one of each for a note and not for a pair.
- [LLMEMORY-5](../LLMEMORY-5/SPEC.md) says what a note's text is.
- No order in which notes are answered counts what a note costs.

## Alternatives considered

- **Length alone.** It is what a file says, and it says nothing of use. Over the ten weeks told of below, the 45 longest notes gave 22% of all the words given, and the 45 costliest 80%.
- **How often a note is opened, or that times its length.** Both found less of what the next two weeks cost, the second clearly less, since a long note is mostly read by its parts.
- **Adding up without fading.** What was read much two months ago stays at the front, and it found less.
- **A half-life of its own.** A half-life of 3 days found a little more than 7, and one of 30 days less. The difference does not earn a second parameter.
- **Putting costly notes later in an answer.** What a note costs says nothing of whether it is wanted.

## Notes

**Note.** That what a note cost tells what it will cost is measured and not proven. On ten weeks of one agent's session logs, 13,068 openings, the ten notes that had cost the most by a day gave 41% of the words of the two weeks after it, on the mean of five such days. The ten longest gave 19%, and the ten that turned out to be the costliest 62%. Of the 45 notes over 2,000 words, no more than two gave that many an opening on any of three days looked at. What the logs had cut short was counted from the length the notes have today.

**Note.** A note is at the front because it is read much, which may be just what it is for. That is why this names notes and changes none.

**Note.** That a note read often should be short is what a good code does with its words, and what languages seem to do with theirs ([background](background/BACKGROUND.md)).
