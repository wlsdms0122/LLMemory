# LLMEMORY-11: When a finding is asked again

Status: accepted

## Summary

A finding asks whether a note should be changed. This spec says what a caller's answer that the note stays as it is holds for: which other findings it answers too, how long it stands, and what is told when the question comes back.

## Motivation

One long note raises several findings. It may be divided, it costs much to read, and it gives too much at once. Whoever keeps the notes looks once, decides that the note stays as it is, and dismisses the finding they were shown. The other two come back in the next round, to someone who does not know that it was decided.

Taking every finding about a note's length for one question is as wrong. Of a note that is read from end to end someone decides that it is not to be divided. That says nothing of whether half of it could go, and a week later it is made half as long.

The caller cannot settle this. It sees the finding in front of it, and which others ask for nothing more than it has just declined is known only where findings are made. Nor does it see what else is open. A flag that says "ask the owner" stays on the note after every finding is dismissed, and brings the same question back to the next round, unless whoever dismisses is told of it. And whoever wants to look at a decision again cannot, when a warning that was dismissed is nowhere to be seen.

## Rules

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `habituation.word_growth` | ρ | 0.5 | 0 to 10 | the growth in words that ends a first dismissal, as a fraction of what the note had |
| `habituation.section_growth` | σ | 2 | 0 to 50 | the growth in parts that ends it |
| `habituation.growth_factor` | φ | 1.5 | 1 to 10 | what each further dismissal multiplies both by |

Setting a parameter outside its range is refused.

### Findings

A finding is a question whether something should be changed. It has a name and a subject:

| | |
|---|---|
| name | `split`, `costly`, or a warning, which is written `lint:` and its code |
| subject | the id of a note, or for a warning that is about no one note, the text the warning gives for what it is about |

Of one name and subject there is one finding, but for a warning that can be raised of several things in one note, such as each id it cites. Then there is one for each of those things. What else a warning says, such as how many words there are, does not tell it from another: a warning that is raised again of the same thing is the same finding.

An error says that something is not of its form. It is written as a warning is, and it is no finding.

A flag is a mark that a caller or an operation put on a note, with a kind and a reason. It is no finding either.

**Note.** What raises a finding, and which codes there are, is not decided here. The cases rest on some that the implementation has, and on the parameters that raise them.

### What a finding asks for

A finding asks for one change or more, and any one of them would answer it:

| Finding | Changes it asks for |
|---|---|
| `split` | divide the note |
| `costly` | divide the note, shorten the note |
| `lint:note-oversized` | divide the note, shorten the note |
| any other | the one that this finding alone asks for |

**Note.** `growth-unbounded` is about a long note too, and asks for something else: that what comes next be written in a new note. Someone who keeps the note whole has not declined that.

### Dismissing a finding

To dismiss a finding is to decline every change it asks for. A dismissal keeps the finding, the reason given for it, and of a note how many words and how many parts its text had. It also keeps m, which is 1 for the first dismissal of a finding and one more for each later one. A later dismissal of a finding takes the place of the one before.

A finding is given by its name and its subject, and where a warning is raised of several things in one subject, by a part of what it says as well. A dismissal is refused when

| What is given | Refused when |
|---|---|
| the name | it is no finding's, or it is an error's |
| the subject | there is no such note |
| a warning | it is not raised of the subject |
| a part of what a warning says | not exactly one of those raised has it, or none is given and several are raised |

`split` and `costly` may be dismissed of any note, raised or not.

A dismissal takes no flag off a note. Its answer names every flag the note still carries, with its kind and reason, in the order of their kinds by code point.

**Note.** A flag was put on the note by a caller for a reason of its own, and LLMemory cannot tell whether a dismissal answers that reason.

### How long a dismissal stands

Words and parts are counted as [LLMEMORY-8](../LLMEMORY-8/SPEC.md#what-an-opening-gives) counts them. Let a dismissal keep w₀ words and s₀ parts, and let the note have w words and s parts now. It stands while

```
w < (1 + ρ · φ^(m - 1)) · max(w₀, 1)    and    s - s₀ < σ · φ^(m - 1)
```

where the right side of each is rounded to the nearest number of nine decimal places, a half going up.

A dismissal of a finding that is about no note always stands. Nothing but the notes, the parameters and a further dismissal has a part in whether one stands. Building the index anew has none.

### What is offered

A finding that is raised is offered when at least one change it asks for is declined by no standing dismissal of the same note.

An offered finding tells of each dismissal of its note that declined a change it asks for:

| Field | What it is |
|---|---|
| `finding` | the finding that was dismissed, a warning as `lint:` and its code |
| `reason` | the reason given, or none |
| `dismissed_at` | when it was dismissed |
| `word_count`, `section_count` | how many words and parts the note had then. A finding about no note has neither |
| `stands` | whether it still stands |

They come by the time of the dismissal, the latest first, and between equals by `finding` in the order of its code points.

A caller may ask for the warnings that are raised and not offered, and they tell the same.

### Notes that change

| Operation | What becomes of the dismissals |
|---|---|
| rename or move a to x | they go with it |
| merge a into b | those of a are b's. Of two of one finding the later is kept, or b's when they are of one time, and its m is the sum of both |
| split a into n notes | they stay with a, and go when it goes |
| delete a | they go |

The dismissals of a note that is [away](../LLMEMORY-1/SPEC.md#notes-that-are-away) are kept.

## Interactions

- [LLMEMORY-8](../LLMEMORY-8/SPEC.md) says which notes are costly and which are oversized. That a finding is not offered changes neither.
- What raises `split` or a warning is not decided here.
- No order in which notes are answered counts a dismissal.

## Alternatives considered

- **One dismissal for all that concerns length.** Whoever dismissed `split` has not said that the note cannot be shorter. In the brain this was measured on, 28 notes had `split` dismissed and `costly` or `note-oversized` after it, and six of them were shorter by a tenth or more at the second dismissal than at the first.
- **Letting a dismissal resolve the flags too.** A flag may say that the owner has yet to decide, or that a fact is in doubt. Neither is answered by the note's length.
- **Answering a search with the reason.** What is known is in the notes. A reason that has to be known beyond the finding belongs in the note.
- **A field of the note that says it stays whole.** It would stand however much the note grew.

## Notes

**Note.** One dismissal of `costly` or of `note-oversized` answers all three findings, and while ρ and σ are above 0 a note that does not grow needs no more than two for them ([proof](proof/PROOF.md#3-one-look-is-enough)).

**Note.** The question comes back more rarely the more often it was answered. While a note only grows, and φ is above 1 and ρ and σ above 0, how often it is asked rises no faster than the logarithm of what was added ([proof](proof/PROOF.md#5-growth-brings-the-question-back-ever-more-rarely)).

**Note.** Which changes a finding asks for was decided and not computed. If a finding is ever answered by a change this table does not name, the table is wrong.
