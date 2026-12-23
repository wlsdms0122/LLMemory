# LLMEMORY-7: The query before

Status: draft

## Summary

A query is seldom asked alone: it goes on from the one just before it. This spec lets the query a session asked last take part in the order in which its next query is answered. The words of the query before are looked for beside those of this one and count for less, and only notes that this query matches are answered with.

## Motivation

[LLMEMORY-3](../LLMEMORY-3/SPEC.md) orders the notes a text matches by that text alone. A text is short, and what it leaves out is often what its caller has just asked about. Someone asks for `link decay` and then for `half-life default`. Several notes speak of a default and of a half-life, and the one about links is no nearer the front for having been asked about a moment ago.

A caller cannot mend this with what there is. Asked as one text, the two queries count alike, so a caller who has moved on is answered about what it has left, and a note that only the query before matches is given as an answer to this one. How much a word counts for is worked out from an index that only LLMemory holds, so only LLMemory can count it for less.

What a session was shown is no substitute for what it asked. LLMemory chose what to show, so an order made from that would be led by its own answers. The query is the caller's.

## Rules

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `priming.weight` | a | 0.25 | 0 to 1 | what a stem of the query before counts for, where a stem of this query counts 1 |

Setting a parameter outside its range is refused.

### Queries of a text

This spec is about queries that are given as a text: a text to search for, and a text asked for what it is related to. Such a query looks for the [stems](../LLMEMORY-3/SPEC.md#the-stem-of-a-cue) of its cues. A query given as an expression of the index's own language has no query before it and is before none. So is asking for notes by their ids, or for the neighbors of one.

That such a query was made, when, in what order, under which label and which stems it looked for is part of the record of use. The stems count for the order of an answer alone. A query whose caller asks for it not to be recorded is answered like any other, and is before none.

### The query before

The query before a query q is the last one, in the order they were asked, for which all of these hold:

- it was asked before q, and no more than G before it
- it carried the same session label as q
- it looked for at least one stem
- the stems it looked for are not, as a set, the stems q looks for, where two stems are the same when they are the same code points

The order is the one they were asked in, within one second too. G is what [`activation.window_gap_sec`](../LLMEMORY-1/SPEC.md#parameters) is when q is asked. It is told from the times of the two queries alone, cut down to whole seconds, whatever happened in between. A query that carries no label has no query before it, since nothing tells who asked what.

**Note.** A query asked again is passed over, so it does not stand before itself. Asked twice with nothing else asked or changed in between, it has one answer, as long as the one before both is no more than G old ([proof](proof/PROOF.md#6-asking-again-gives-the-same-answer)).

**Note.** The query before is the last asked and not the last that was of use: one that matched nothing is still what the session asked. A reading in between changes nothing.

**Note.** Only the stems have to be known of a query that was asked, and G may be raised to 7,200 seconds, so they have to be known for that long. A text cut short may have other cues than the whole, so the stems are told from the whole text.

### The order of an answer

Let a be what the parameter is when q is asked. Let Q(e) be the [score of an entry](../LLMEMORY-3/SPEC.md#the-order-of-the-match) e for q, and B(e) its score for the query before, both over the entries as they are when q is asked. Where there is no query before, B is 0. An entry in which a stem of q occurs scores

```
S(e) = Q(e) + a · B(e)
```

and an entry in which none does is not scored. A note scores what its best entry scores, rounded to the nearest number of nine decimal places, a half going up. The notes that q matches are ordered by the greater score, and between equals by the id that comes first by code point. An answer of at most k notes is the first k.

This is the order in which a search answers, and the order in which [a walk](../LLMEMORY-2/SPEC.md#where-a-walk-starts) for a text takes its starting notes.

**Note.** S is what BM25 gives a query whose words have weights: a stem that only q looks for has weight 1, one that only the query before looks for has a, and one that both look for has 1 + a.

**Note.** The query before changes the order of an answer and never which notes match. A text that nothing matches is answered with nothing, whatever was asked before it ([proof](proof/PROOF.md#2-what-matches-does-not-change)).

**Note.** A note that shares nothing with the query before passes no other note ([proof](proof/PROOF.md#3-a-note-rises-only-by-what-it-shares-with-the-query-before)).

**Note.** Neither what the session was shown, nor what it read, nor anything it asked earlier than the query before has a part in the order ([proof](proof/PROOF.md#5-an-answer-does-not-lead-the-next)).

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) says what a session label and G are. A query shows notes and opens none, so what this spec does to an order is no evidence for a link.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) starts from the notes in this order, so the query before can change which notes a walk starts from.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) says which notes a text matches, and what an entry scores for a text. Its order is this one where there is no query before.
- [LLMEMORY-6](../LLMEMORY-6/SPEC.md) looks for the text of a note, which nobody asked, so its order is LLMEMORY-3's.

## Alternatives considered

- **What the session was given, by its tags.** The notes that carried the tags of what was given of late came first. Measured, it found no more, and less the more it counted: about a third of what is given is notes that are read at every start, so their tags were the ones that counted. It also leads itself, since what is raised is given and what is given is raised.
- **Both queries as one text.** It is near this rule with a at 1, but the two share 15 cues, a stem both look for counts once and not twice, and a note that only the query before matches is answered with. Measured, it found a little more, and lost several times as much of what this query alone had found.
- **Answering with notes that only the query before matches.** Measured, it found about 1 in 100 more of the notes wanted. A query about something no note speaks of would then be answered with notes about something else.
- **Adding what places count for,** (30 - j) / 30 at place j of each match, in place of scores. Measured, it found a little less. A place says nothing of how much better one match is than the next, and it needs a number of places that are counted.
- **More than one query before,** each counting a times what the one after it does. Measured at the default it found no more, and at a half about 1 in 200 more. It costs a match for each.
- **Raising what the session has read already, or lowering it.** Raising it finds more of what is read again and less of what is new, and lowering it the reverse. Which of the two is wanted, the caller knows and LLMemory does not.

## Notes

**Note.** That this chooses well is measured and not proven. On ten weeks of one agent's record, 1739 queries were asked again in the order they came, 1053 of them with a query before, and the notes opened after each and before the next query were looked for in its answer. Of 2166 openings the text alone had 31.0% among the first five and 37.7% among the first ten, and this rule had 32.2% and 39.1%. Of the 508 that were the session's first opening of the note it was 27.8% and 35.2% against 29.1% and 37.2%. The intervals that the comparison gives for these four differences are above 0, the last only just.

**Note.** With a query that another session had asked at about that time in place of the session's own, the gain was gone. At the default what was left was within what the comparison can tell of 0. At a weight of a half, of the first openings 1 in 100 less were found among the first five and 2 in 100 less among the first ten, the second more than the comparison leaves to chance. A caller who turns to something else is in much that place. This is why the default is a quarter: with the session's own query a half found about as much among the first five, and only among the first ten more.

**Note.** Which session had asked was not recorded for most of these queries and was worked out from the commands the agent had run. A few sessions asked most of the queries, about seventy rules were compared on them, and what was read was partly chosen by having been shown in the order of its time.

**Note.** The shape of the rule is one that models of human memory have. In ACT-R what is most active is what is remembered, and the activation of a memory is a sum over what is attended to: each cue adds its own weight times how strongly it is tied to that memory ([Anderson, Reder and Lebiere, 1996](https://doi.org/10.1006/cogp.1996.0007)). S is such a sum, with stems for cues. In the temporal context model the context a memory is cued by is a share of the context before it and what has come in since ([Howard and Kahana, 2002](https://doi.org/10.1006/jmps.2001.1388)). The query before is that share cut off after one step, and more than one query before, among the alternatives, is the share carried on.

**Note.** It is not those models. ACT-R has a limited amount of attention to share among its cues, and here what the query before counts for is not taken from this one. Context fades, and here the query before counts the same until G and nothing after. A context can bring to mind what the present cue does not, and here it cannot, so that a text nothing matches is answered with nothing. Priming in its common sense, a word made easier to recognize by a related one, is mostly gone within seconds or after one word in between ([Meade, Hutchison and Rand, 2010](https://doi.org/10.1016/j.jml.2009.11.009)), so it lends no support to a G of minutes. The models say where to look. That a counts a quarter, and that it helps at all, rests on the measurements above.

**Note.** Adding is also what evidence calls for. BM25 stands for the log odds that a document is relevant, with the terms taken to be independent of one another once it is known whether it is ([Robertson and Zaragoza, 2009](https://doi.org/10.1561/1500000019)), and independent evidence adds in log odds. Read so, a says how far what was asked before is evidence of what is wanted now. BM25 only approximates those odds, so this is a reason for the sum and no proof of it.

**Note.** An answer takes a second match, over the same entries, so it costs at most about twice what it does without a query before.

**Note.** Some things here have no case, since a case has no form for them. An implementation holds these by tests of its own:

- that an expression has no query before it and is before none
- that asking for the neighbors of a note is before none
- that times are cut down to whole seconds
