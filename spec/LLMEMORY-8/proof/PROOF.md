# Proof

What [the spec](../SPEC.md) says of its rules, proven from them. Arithmetic is exact except in 7. Write q(s) = 2^(-s / h) for what a time s leaves. It is positive, q(0) = 1, and q(r + s) = q(r) · q(s).

## 1. There is one answer, and asking for more only adds to its end

C and O are finite sums over the openings by t, which are given. Notes are compared by C and then by id, and no two have one id, so the order is total. An answer of k is the first k of it. ∎

## 2. When it is worked out does not matter

Let C be worked out at u and kept as one number, and let W be given at v ≥ u. By q(t - tᵢ) = q(v - tᵢ) · q(t - v), working out at v, adding W, and working out at t gives

```
(C(u) · q(v - u) + W) · q(t - v) = C(u) · q(t - u) + W · q(t - v)
```

which is the sum the spec writes. So one number and its time stand for every opening before it. The same holds of O. It holds across a change of h, since the spec works both out at the change. ∎

The sum over the notes is kept too: a rename moves C, a merge adds two, and a split makes n parts of C / n. None of them changes Σ C or Σ O at the time it is done, and by the above not at any later time, but for a deletion, and for a note that is away, which is not counted while it is. ∎

## 3. Words a day are words a day

Let a note give W words every d days, for long, and let h stay what it is. Just after an opening C is W · (1 + q(d) + q(2d) + …), which tends to W / (1 - q(d)). Until the next one it fades by q, so its mean over the d days between is

```
W / (1 - q(d)) · (1/d) · ∫₀ᵈ q(s) ds = W / (1 - q(d)) · (1/d) · (h / ln 2) · (1 - q(d)) = (W / d) · h / ln 2
```

Times ln 2 / h that is W / d. ∎

At one moment it is above that just after an opening and below it just before the next, by a factor of at most 1 / q(d).

## 4. Time alone changes no order

Let there be no opening between t and t + s, and the same notes throughout, none of them merged or split. Then every C is multiplied by the same q(s) > 0, and so is their sum. So the order, every share, and by the same argument for O every C / O, stay as they are. When h is changed between them, each C is still multiplied by one factor that is the same for all. ∎

## 5. An oversized note was read so

C / O is a mean of the Wᵢ with weights q(t - tᵢ) > 0, so it lies between the least and the greatest of them. When it is at least L, the greatest is, and when every one is less than L, so is the mean.

A merge adds the sums of two notes, and a split multiplies both sums of one by 1 / n, which leaves their ratio. So C / O of any note is such a mean over its own openings and those of the notes whose cost came to it. ∎

## 6. The costliest are where shortening can save the most

Suppose what is to be given of each note is in proportion to C, and that a note made shorter by a part r of its text gives less by that part at every opening. Shortening the notes of a set A saves r · Σ C(n) over A. Among sets of k notes that is greatest for the k with the greatest C, since exchanging any note of A for one outside it with a greater C raises the sum. ∎

Length is not in this. Of two notes that cost the same, the shorter is opened more, and the same part of it is fewer words to rewrite.

## 7. In double precision

Each step rounds, so C and O are off by a few units in the last place for each opening and each time they are kept. Two notes opened by the same retrievals and giving as many words are worked out by the same steps, so they are equal and ordered by id. Two whose C is equal only by different steps may be ordered either way. C / O is rounded to nine places before it is held to L, so openings that all gave L words make a note oversized however long ago they were. ∎

## What is not proven

That what a note cost tells what it will cost, on which 6 rests, is measured, and the spec's Notes say how. How far a note can be shortened and still say what it is for is not LLMemory's to know. That h is the one of LLMEMORY-1 is a choice.
