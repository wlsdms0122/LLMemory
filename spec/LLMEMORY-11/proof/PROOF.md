# Proof

What [the spec](../SPEC.md) says of its rules, proven from them. Write A(f) for the changes a finding f asks for, which are never none, and D for the changes that the standing dismissals of a note decline together. A finding f that is raised is offered exactly when A(f) is not contained in D.

## 1. There is one answer, and the order of dismissals does not matter

Whether a dismissal stands is told by numbers that are given. D is a union, and a union does not depend on the order of its parts. So for the same dismissals, what is offered is the same in whatever order they were made. When two of them are of different findings and are made of the same text, exchanging them changes neither what they keep nor m, so D is the same. ∎

## 2. Nothing is hidden that was not declined

Let f be raised and not offered. Then A(f) ⊆ D, so each change in A(f) is in A(g) for some g whose dismissal stands, and whoever dismissed g declined it, of this note or of one that was merged into it. ∎

The other way round, no finding that a dismissal of its own would have hidden is offered: when the dismissal of f stands, A(f) ⊆ D. So never more is offered than if each finding were hidden by its own dismissal alone. ∎

## 3. One look is enough

By the table A(split) = {divide} and A(costly) = A(note-oversized) = {divide, shorten}. When a dismissal of either of the last two stands, D holds both changes, and with them all three sets. When only that of `split` stands, D is {divide} and the other two are offered when they are raised.

While the note does not grow in words or parts every dismissal of it stands, as long as ρ and σ are above 0 and it has at least one word, since then w ≤ w₀ < (1 + ρ · φ^(m - 1)) · w₀ and s - s₀ ≤ 0 < σ · φ^(m - 1). So after `split` and one of the other two nothing of the three is offered, and that is two. ∎

## 4. Upkeep brings nothing back

What decides whether a dismissal stands is w, s, w₀, s₀, m and the parameters. Building the index anew reads the same texts and so gives the same w and s, and it changes none of the rest. ∎

## 5. Growth brings the question back ever more rarely

Take one finding of a note of which neither the words nor the parts ever become fewer, dismissed again each time it comes back, with φ > 1 and ρ, σ > 0. Let it have w₁ ≥ 1 words and s₁ parts at the first dismissal and w, s now, and let it have come back k times. Each time, the words or the parts had reached the bar. Let i of the k be by the parts. The bar of the m-th dismissal grows with m, so the least that those i can have added is that of the first i dismissals:

```
s - s₁ ≥ σ · (1 + φ + … + φ^(i - 1)) = σ · (φ^i - 1) / (φ - 1)
```

so i ≤ log(1 + (s - s₁) · (φ - 1) / σ) / log φ. The other k - i were by the words, and each multiplied them by at least 1 + ρ, so k - i ≤ log(w / w₁) / log(1 + ρ). Both bounds are logarithms of what was added. ∎

A note that is cut and grows again is measured from the shorter text, and the bounds do not hold for it. Rounding the bars moves each by less than 10⁻⁹, which can matter only to parameters within as much of the ends of these conditions.

## What is not proven

That dividing and shortening are all that `costly` and `note-oversized` ask for, and that the default ρ, σ and φ bring a question back at the right time. The first is a decision, and the second was never measured.
