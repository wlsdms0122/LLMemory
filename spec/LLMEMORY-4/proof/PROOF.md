# What follows from LLMEMORY-4

What [LLMEMORY-4](../SPEC.md) says of its rules, proven from them. Times are whole seconds, and requests that carry one label are taken one after another.

## 1. There is one answer

Which notes govern an action is fixed by the notes, and which are held back by the ids that were opened and given before under the label, and when. Both are sets. No two notes have one id, so the order by id is total, and a set in a total order is one list. ∎

## 2. A session is given a note at most once in any G seconds and a second

Let a request under a label give a note at t, and a later one under the same label give it at t'. The first is a giving under the label, so were t' - t at most G the second would hold the note back. So t' - t is at least G + 1.

Givings of one note under one label are therefore at least G + 1 apart, as long as G stands and the note keeps its id, and in a stretch from t to t + T there are at most 1 + ⌊T / (G + 1)⌋ of them. With the default that is at most four an hour, however many requests there are.

It is also not put off for ever. A request that holds a note back is no giving, so after the last opening or giving at t the first request later than t + G that takes an action the note governs gives it. ∎

## 3. No action is left without the note it had

Let N(n) be what a note n names. One thing is taken from elsewhere: a split makes at least two notes ([LLMEMORY-1](../../LLMEMORY-1/SPEC.md#notes-that-change)). Which notes are stale after an operation is a rule here. Suppose some note that is not stale names an action. After an operation some such note still does, unless the operation deletes the note, marks it stale, sets its `governs`, or merges it into a stale note or without its file. By the operation:

- **A rename** gives x the N(a) of a, and x is as stale as a was.
- **A merge** gives b the union of N(b) and N(a). If b is not stale, what a or b named is named by b, which is not stale. If b is stale, b named nothing that counts, and what a named is lost to a stale note, which is one exception. The other is an a whose file is gone, which adds nothing.
- **A split** leaves a with N(a) when a keeps some text, and otherwise gives N(a) to each note it makes. There are at least two of them, and none is stale.
- **Any other operation** leaves N as it was. ∎

A merge and a split can add: merging a stale note into one that is not, or splitting a stale note away, makes what it named govern again. Its text now stands in a note its author did not mark, so this is what the author said.

## 4. Giving changes nothing decided elsewhere

[LLMEMORY-1](../../LLMEMORY-1/SPEC.md) works a weight out from links, parameters, and the events of activity windows. [LLMEMORY-2](../../LLMEMORY-2/SPEC.md) and [LLMEMORY-3](../../LLMEMORY-3/SPEC.md) work their answers out from weights, notes, terms, and parameters, and [LLMEMORY-7](../../LLMEMORY-7/SPEC.md) orders them by what a session asked before. A giving is by its rule no event and no query, and it makes no link and sets no parameter, so none of these is a function of it. Two brains that differ only in what notes name and in what was given therefore have the same weights and the same answers, as long as their users do the same.

That last assumption is not idle. The purpose is that a user who is given a note opens it, and an opening is an event. What is ruled out is that LLMemory's own giving feeds what it learns. ∎

## What is not proven

That a note given is opened, or that what is then written is better for it. Both are for measuring.
