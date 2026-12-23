# LLMEMORY-6: The neighbors of a note

Status: accepted

## Summary

Whoever has a note open can ask which notes are nearest to it. This spec decides which those are and in what order: a note is near another by the words they share, by the entities they share and by what links them. Each of the three counts from 0 to 1, and the nearest is the one whose sum is greatest.

## Motivation

[LLMEMORY-3](../LLMEMORY-3/SPEC.md) finds notes from a text, and [LLMEMORY-2](../LLMEMORY-2/SPEC.md) finds what notes lead to over their links. Neither answers what is near one note. A note nobody has linked yet is reached by its words, and a note that says the same thing in other words by its links. A note about the same person or product may share neither: the word that names it is one among hundreds in a long note, and its writer has said in the front matter that it matters. These are over different notes and in different units, and only LLMemory has them all, so joining them is its to do.

How they are joined decides what a link says. Suppose what a link counts for is divided by the greatest that any link of the note counts for. A note whose only link is one that is nearly forgotten then has a neighbor that counts as much as a citation would. And as the strongest link of a note fades, the notes it was split with rise beside it, though nothing about those has changed.

## Rules

### What is asked

The question names a note, a, and how many neighbors to give, a whole number not less than 0, and 10 when it is not said. It is refused when there is no such note, and when the number is not of that form. The note may be stale.

### What two notes share

For a note n other than a:

| Part | Value |
|---|---|
| T(n), by words | (30 - j) / 30, when n is at place j in the order below and j is less than 30, and otherwise 0 |
| E(n), by entities | how many entities both notes name, over how many either names, and 0 when neither names one |
| L(n), by links | what the pair of a and n [counts for](../LLMEMORY-2/SPEC.md#what-a-pair-counts-for) when it is [followed](../LLMEMORY-1/SPEC.md#the-weight-of-a-pair), in either direction, and otherwise 0 |

The order is that of the notes which a's title, a line feed and a's text, taken as one text, [match](../LLMEMORY-3/SPEC.md#the-order-of-the-match), with a left out. The first is at place 0. What a session asked before does not change it.

The entities of a note are the different texts its front matter [lists under `entities`](../LLMEMORY-5/SPEC.md#what-a-file-holds). Two are the same when they are the same code points.

### The order of the neighbors

The neighbors of a are the notes other than a that are not stale and that are at one of the first 30 places, name an entity that a names, or are joined to a by a followed pair. The score of a neighbor is

```
S(n) = T(n) + E(n) + L(n)
```

rounded to the nearest number of nine decimal places, a half going up. Neighbors are ordered by the greater score, and between equals by the id that comes first by code point. An answer of k neighbors is the first k. Each is given with its score.

**Note.** A note that shares words with a and nothing else never comes before one that a citation joins to a, unless it is the best match, the two are equal and its id comes first ([proof](proof/PROOF.md#4-words-alone-do-not-pass-a-citation)).

**Note.** What a link counts for here depends on that pair alone. While no text changes, a neighbor's score does not change when another link of a is made, strengthened or forgotten, and nothing rises by being left unused ([proof](proof/PROOF.md#3-a-link-says-nothing-of-another-note)).

**Note.** While the parameters stand, [a proposal alone is never followed](../LLMEMORY-1/proof/PROOF.md#5-a-proposal-alone-is-never-followed), so nothing becomes a neighbor by a proposal alone.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) gives the weight of a pair and the floor at which it is followed. Asking for neighbors shows notes and opens none, so it is not evidence.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) gives what a followed pair counts for. L is the activation a walk from a alone gives at distance 1.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) gives the words of a text, their stems and the order of the match. A note's own text is a text like any other, so it is looked for by its first 15 cues.
- [LLMEMORY-5](../LLMEMORY-5/SPEC.md) says how a file lists entities, and that a note which is away is no note.

## Alternatives considered

- **Dividing by the strongest link of the note.** It makes the strongest link of every note count 1, whatever it weighs.
- **Counting a link that is under the floor for its weight.** A proposal alone would then make a neighbor on its caller's word, which LLMEMORY-1 keeps from happening everywhere else.
- **Dividing a place by how many notes match, and not by 30.** Where fewer than 30 match, one more note that matches worse than all of them would raise every other but the best.
- **The score of the match in place of the place.** It has no greatest value, so it needs a number to divide by, such as the score of the best match. Measured, it found a few more of the most read notes and no more of the others.
- **Looking for every word of the note.** Measured as in the Notes, every stem found 33% where the first 15 cues found 29%, and every whole word 31%. Most of that is the forty most read notes. Of the others whole words found 1.4 in 100 more and stems 0.4, and of those that the opened note does not name both found fewer, none of it by more than the comparison could tell. It takes more than twenty times as long to answer, and a second rule for what of a text is looked for.
- **The first 30 cues.** They found about 1.5 in 100 more, with and without the most read notes, which is just more than the comparison can tell, and no more of the notes that the opened note does not name. A note then would be looked for otherwise than the same text given by a user.
- **Links first, then words,** or a fixed number of places for each. Neither did better.

## Notes

**Note.** That the sum chooses well is measured and not proven. On ten weeks of one agent's record, 1962 notes opened just after another note had been opened alone were looked for among the first ten neighbors of that note. This order found 29% of them. Without the forty most read notes there were 855, and it found 23%. The order used before, which divided by the strongest link, had no floor and looked for every whole word of three characters or more, found 30% and 24%. The first difference is at the edge of what the comparison can tell and the second is within it. About half of each comes from the links, which now say less of notes that are nearly forgotten. What is gained is that each part means what the other specs say it means.

**Note.** About twenty other ways of joining the parts were compared on that record, among them other weights for words and links, adding what is learned to what is asserted, and joining by reciprocal places. None found more of the notes that are not the most read by more than the comparison could tell, so that the three count alike is a choice and not a finding. So is 30.

**Note.** Entities changed little on that record. Of 737 notes 84 named any.

**Note.** A case writes whole numbers alone, so that a number of neighbors which is not whole is refused is held by a test of its own.

**Note.** Which notes are proposed for merging is worked out over these neighbors, and is not decided here.

**Note.** Joining what two notes say with what has been learned of them has a likeness in models of human recall ([background](background/BACKGROUND.md)). They multiply where this adds.
