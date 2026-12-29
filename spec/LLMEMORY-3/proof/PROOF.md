# Proof

What [the spec](../SPEC.md) says of its rules, proven from them. A text and an entry are here what they are once put in Normalization Form C, and a word is what was cut from that. |w| is how many characters w has. u ≤ w says that w starts with u. Arithmetic is exact except where it says otherwise.

## 1. An ending of one or two syllables never hides a word

Let s have at least two characters, and let e and e' be endings of at most two Hangul syllables each, or none. Then the stem of the cue `se` is a beginning of s, so it occurs wherever a note has a word that starts with `se'`.

Let t be how many Hangul syllables `se` ends with, so t ≥ |e|. The stem's length is max(|se| - min(2, t), 2). Since |e| ≤ 2 and |e| ≤ t, |se| - min(2, t) ≤ |se| - |e| = |s|. And 2 ≤ |s|. So the stem is no longer than s, and both are beginnings of `se`, so the stem is a beginning of s. s is a beginning of `se'`. ∎

It is assumed that `se` is among the cues of the text, and that the tokenizer takes the first character of s, which is a letter or a number, for one. It does so for all but 21 letters of two scripts, New Tai Lue and Vedic. The tokenizer goes through a word from its start, so what it makes of a beginning is a beginning of what it makes of the word: the same words but for the last, and a beginning of that one. So the stem occurs where `se'` is written, also when a mark parts it into several words.

The bound is what the rule cuts. For an ending of three syllables the stem is s and the first of them, and `se'` meets it only when e' starts with that syllable.

## 2. Either form finds the other

1 reads the same with e and e' exchanged. So for s, e and e' as there, where both are among the cues of a text that writes them, a text that writes `se` finds a note that writes `se'`, and a text that writes `se'` finds a note that writes `se`. ∎ A word that is left out, such as `우리`, finds nothing, though `우리는` does.

This is not so of any two words that meet. `데이터` finds `데이트`, and both are cut to `데이`. But `link` finds `linking`, and `linking` does not find `link`, since nothing is cut from a word that does not end in Hangul.

## 3. Nothing a whole word finds is lost

A stem is a beginning of its cue, and the cue is a beginning of itself. So, as in 1, a stem occurs in an entry wherever its cue does, and every note that matches with whole words matches with stems. ∎

Its place may be later, since more notes match and idf changes with n.

## 4. A stem's idf is not greater than its cue's

By 3, the n of a stem is at least the n of its cue. (N - n + 0.5) / (n + 0.5) falls as n grows, and so does its logarithm. So while both logarithms are greater than 0.000001, idf of the stem is not greater. Where the stem's logarithm is not, its idf is at most 0.000001 or its logarithm, and the cue's could be less only when the cue's logarithm is greater than 0 and less than 0.000001.

Then (N - n + 0.5) / (n + 0.5) - 1 = (N - 2n) / (n + 0.5) is greater than 0 and less than 0.0000011. N - 2n is a whole number, so it is at least 1, and n is over 900,000. An index of under a million entries has N under 1,000,000 and n under N / 2, so this does not happen in it. ∎

## 5. There is one answer

The cues of a text are fixed: its words are longest runs, and two different words do not first occur at one place, so the order of the cues is total. Stems and their own words are fixed by cues, occurrences by these and the entries, and scores by these. No two notes have one id, so the order of the notes is total. An answer of k notes is the first k of one order, so it begins every longer one. ∎

This is of exact arithmetic. In double precision a score is off by a few times 2^(-52) of itself, which for a score under 100 is under 10^(-13), and rounding hides it unless the score is that near to where the rounding turns.

## 6. The own words change the order and not the notes

Let w be an own word of the stem p. By the rules it is a cue that was cut to p, or p itself, so p is a beginning of w. As in 1, what the tokenizer makes of p is what it makes of w but for the last word, and a beginning of that one. So where w occurs p occurs, and f of p is at least f of w in every entry, and n of p at least n of w.

A note matches when a stem occurs in one of its entries, and no own word is in that rule. So they change none of the notes that match. And max(s(p), s(w), ...) ≥ s(p), so no entry scores less than by the stems alone, nor does a note, whose score is that of its best entry. ∎

Where every entry with p has w as often, s(w) = s(p) and nothing changes. A name that no other word starts with, such as `KYC` where no note writes a particle after it, is scored as by its stem.

An entry in which p occurs f times in all, and w each of those times, is raised from idf(p) to idf(w) at the same f. By how much hangs on how few of the entries with p have w: with both logarithms greater than 0.000001 it is ln((N - m + 0.5)(n + 0.5) / ((N - n + 0.5)(m + 0.5))) for m entries with w and n with p. No number is chosen in it, past which a word would begin to count.

## What is not proven

That the tokenizer's tables and the text's categories take the same characters for letters was found by asking SQLite 3.47.1 about every letter and number of Unicode 15, but for the 21 of 1, and is not proven. That the first notes are the ones wanted is measured, and the spec's Notes say how. That endings are mostly of one or two syllables is a fact about Korean and not about these rules, and 1 says only what follows for those that are. How many other words share a beginning is a fact about the notes.
