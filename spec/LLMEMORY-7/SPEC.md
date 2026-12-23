# LLMEMORY-7: The question before

Status: draft

## Summary

A question is seldom asked alone: it goes on from the one just before it. This spec lets the question a session asked last take part in the order in which its next question is answered. The words of the question before are looked for beside those of this one and count for less, and only notes that this question matches are answered with.

## Motivation

[LLMEMORY-3](../LLMEMORY-3/SPEC.md) orders the notes a text matches by that text alone. A text is short, and what it leaves out is often what its caller has just asked about. Someone asks for `link decay` and then for `half-life default`. Several notes speak of a default and of a half-life, and the one about links is no nearer the front for having been asked about a moment ago.

A caller cannot mend this with what there is. Asked as one text, the two questions count alike, so a caller who has moved on is answered about what it has left, and a note that only the question before matches is given as an answer to this one. How much a word counts for is worked out from an index that only LLMemory holds, so only LLMemory can count it for less.

What a session was shown is no substitute for what it asked. LLMemory chose what to show, so an order made from that would be led by its own answers. The question is the caller's.

## Rules

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `priming.weight` | a | 0.25 | 0 to 1 | what a stem of the question before counts for, where a stem of this question counts 1 |

Setting a parameter outside its range is refused.

### What a question is

A question is a text given to a search, or a text asked for what it is related to. It looks for the [stems](../LLMEMORY-3/SPEC.md#the-stem-of-a-cue) of its cues. An expression of the index's own language is no question, and neither is asking for a note by its id or for its neighbors.

A question whose caller asks for it not to be recorded is answered like any other, and is before no question. One that is refused is before none either.

### The question before

The question before a question q is the last one, in the order they were asked, for which all of these hold:

- it was asked before q, and no more than G before it
- it carried the same session label as q
- it looked for at least one stem
- the stems it looked for are not, as a set, the stems q looks for, where two stems are the same when they are the same code points

G is what [`activation.window_gap_sec`](../LLMEMORY-1/SPEC.md#parameters) is when q is asked, and times are cut down to whole seconds. A question that carries no label has no question before it, since nothing tells who asked what.

**Note.** A question asked again is passed over, so it does not stand before itself, and asking twice gives one answer ([proof](proof/PROOF.md#6-asking-again-gives-the-same-answer)).

**Note.** The question before is the last asked and not the last that was of use: one that matched nothing is still what the session asked. A reading in between changes nothing.

**Note.** Only the stems have to be known of a question that was asked, and G may be raised to 7,200 seconds, so they have to be known for that long. A text cut short may have other cues than the whole, so the stems are told from the whole text.

### The order of an answer

Let Q(e) be the [score of an entry](../LLMEMORY-3/SPEC.md#the-order-of-the-match) e for q, and B(e) its score for the question before, both over the entries as they are when q is asked. Where there is no question before, B is 0. An entry in which a stem of q occurs scores

```
S(e) = Q(e) + a · B(e)
```

and an entry in which none does is not scored. A note scores what its best entry scores, rounded to the nearest number of nine decimal places, a half going up. The notes that q matches are ordered by the greater score, and between equals by the id that comes first by code point. An answer of at most k notes is the first k.

This is the order in which a search answers, and the order in which [a walk](../LLMEMORY-2/SPEC.md#where-a-walk-starts) for a text takes its starting notes.

**Note.** S is what BM25 gives a question whose words have weights: a stem that only q looks for has weight 1, one that only the question before looks for has a, and one that both look for has 1 + a.

**Note.** The question before changes the order of an answer and never which notes match. A text that nothing matches is answered with nothing, whatever was asked before it ([proof](proof/PROOF.md#2-what-matches-does-not-change)).

**Note.** A note that shares nothing with the question before passes no other note ([proof](proof/PROOF.md#3-a-note-rises-only-by-what-it-shares-with-the-question-before)).

**Note.** Neither what the session was shown, nor what it read, nor anything it asked earlier than the question before has a part in the order ([proof](proof/PROOF.md#5-an-answer-does-not-lead-the-next)).

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) says what a session label and G are. A question shows notes and opens none, so what this spec does to an order is no evidence for a link.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) starts from the notes in this order, so the question before can change which notes a walk starts from.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) says which notes a text matches, and what an entry scores for a text. Its order is this one where there is no question before.
- [LLMEMORY-6](../LLMEMORY-6/SPEC.md) looks for the text of a note, which nobody asked, so its order is LLMEMORY-3's.

## Alternatives considered

- **What the session was given, by its tags.** The notes that carried the tags of what was given of late came first. Measured, it found no more, and less the more it counted: about a third of what is given is notes that are read at every start, so their tags were the ones that counted. It also leads itself, since what is raised is given and what is given is raised.
- **Both questions as one text.** It is this rule with a at 1, but for the cues that no longer fit in 15. Measured, it found a little more, and lost several times as much of what this question alone had found.
- **Answering with notes that only the question before matches.** Measured, it found about 1 in 100 more of the notes wanted. A question about something no note speaks of would then be answered with notes about something else.
- **Adding what places count for,** (30 - j) / 30 at place j of each match, in place of scores. Measured, it found a little less. A place says nothing of how much better one match is than the next, and it needs a number of places that are counted.
- **More than one question before,** each counting a times what the one after it does. Measured at the default it found no more, and at a half about 1 in 200 more. It costs a match for each.
- **Raising what the session has read already, or lowering it.** Raising it finds more of what is read again and less of what is new, and lowering it the reverse. Which of the two is wanted, the caller knows and LLMemory does not.

## Notes

**Note.** That this chooses well is measured and not proven. On ten weeks of one agent's record, 1739 questions were asked again in the order they came, 1053 of them with a question before, and the notes opened after each and before the next question were looked for in its answer. Of 2166 openings the text alone had 31.0% among the first five and 37.7% among the first ten, and this rule had 32.2% and 39.1%. Of the 508 that were the session's first opening of the note it was 27.8% and 35.2% against 29.1% and 37.2%. The intervals that the comparison gives for these four differences are above 0, the last only just.

**Note.** With a question that another session had asked at about that time in place of the session's own, the gain was gone. At the default what was left was within what the comparison can tell of 0. At a weight of a half, of the first openings 1 in 100 less were found among the first five and 2 in 100 less among the first ten, the second more than the comparison leaves to chance. A caller who turns to something else is in much that place. This is why the default is a quarter: with the session's own question a half found about as much among the first five, and only among the first ten more.

**Note.** Which session had asked was not recorded for most of these questions and was worked out from the commands the agent had run. A few sessions asked most of the questions, about seventy rules were compared on them, and what was read was partly chosen by having been shown in the order of its time.

**Note.** An answer takes a second match, over the same entries, so it costs at most about twice what it does without a question before.

**Note.** That an expression is no question, and that a question not recorded is before none, are held by tests of their own, since a case has no form for the first and says of the second only that nothing was recorded.
