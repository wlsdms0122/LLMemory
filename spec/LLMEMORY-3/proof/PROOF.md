# What follows from LLMEMORY-3

What [LLMEMORY-3](../SPEC.md) says of its rules, proven from them. |w| is how many characters w has. u ≤ w says that w starts with u. Arithmetic is exact except where it says otherwise.

## 1. An ending of one or two syllables never hides a word

Let s have at least two characters, and let e and e' be endings of at most two Hangul syllables each, or none. Then the stem of the cue `se` is a beginning of s, so it occurs wherever a note has a word that starts with `se'`.

Let t be how many Hangul syllables `se` ends with, so t ≥ |e|. The stem's length is max(|se| - min(2, t), 2). Since |e| ≤ 2 and |e| ≤ t, |se| - min(2, t) ≤ |se| - |e| = |s|. And 2 ≤ |s|. So the stem is no longer than s, and both are beginnings of `se`, so the stem is a beginning of s. s is a beginning of `se'`. ∎

It is assumed that `se` is a word of the text that is among its cues, and that s holds no `_`. With `_` in s the stem is several words, of which all but the last are those of s and the last begins the one of s in its place, so it occurs wherever `se'` is written, by the same argument.

The bound is what the rule cuts. For an ending of three syllables the stem is s and the first of them, and `se'` meets it only when e' starts with that syllable.

## 2. Either form finds the other

1 reads the same with e and e' exchanged. So for s, e and e' as there, a text that writes `se` finds a note that writes `se'`, and a text that writes `se'` finds a note that writes `se`. ∎

This is not so of any two words that meet. `데이터` finds `데이트`, and both are cut to `데이`. But `link` finds `linking`, and `linking` does not find `link`, since nothing is cut from a word that does not end in Hangul.

## 3. Nothing a whole word finds is lost

A stem is a beginning of its cue, and the cue is a beginning of itself. So a stem occurs in an entry wherever its cue does, and every note that matches with whole words matches with stems. ∎

Its place may be later, since more notes match and idf changes with n.

## 4. Cutting never makes a cue count for more

By 3, the n of a stem is at least the n of its cue. (N - n + 0.5) / (n + 0.5) falls as n grows, and so does its logarithm. So while both logarithms are greater than 0.000001, idf of the stem is not greater. Where the stem's logarithm is not, its idf is at most 0.000001 or its logarithm, and the cue's could be less only when the cue's logarithm is greater than 0 and less than 0.000001.

Then (N - n + 0.5) / (n + 0.5) - 1 = (N - 2n) / (n + 0.5) is greater than 0 and less than 0.0000011. N - 2n is a whole number, so it is at least 1, and n is over 900,000. An index of under a million entries has N under 1,000,000 and n under N / 2, so this does not happen in it. ∎

## 5. There is one answer

The cues of a text are fixed: its words are longest runs, and two different words do not first occur at one place, so the order of the cues is total. Stems are fixed by cues, occurrences by stems and entries, and scores by these. No two notes have one id, so the order of the notes is total. An answer of k notes is the first k of one order, so it begins every longer one. ∎

In double precision the terms of a score are added in the order of the cues, so two entries whose terms are the same get the same score, and the order is as fixed as with exact arithmetic. Two scores that differ by less than the rounding may come in either order, the same one each time.

## What is not proven

That the first notes are the ones wanted is measured, and the spec's Notes say how. That endings are mostly of one or two syllables is a fact about Korean and not about these rules, and 1 says only what follows for those that are. How many other words share a beginning is a fact about the notes.
