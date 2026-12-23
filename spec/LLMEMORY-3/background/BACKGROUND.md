# Where LLMEMORY-3 comes from

What is known of human memory that [LLMEMORY-3](../SPEC.md) is like, and where it parts from it. Nothing here is a rule or shows that a rule is right. BM25 comes from the search of documents and not from the study of memory, stems come from how Korean is written, and that they choose well rests on the measurements in the spec's [Notes](../SPEC.md#notes).

## What it is like

**A cue tied to much brings back little.** The more there is in memory that a cue goes with, the less it helps to recall any one of them. This is called cue overload ([Poirier et al., 2012](https://doi.org/10.1037/a0024956), who review it). The idf of a stem says the same of notes: the more entries it occurs in, the less it counts for.

## Where it parts

- **How fast a cue loses its worth.** In an experiment that review describes, recall fell in inverse proportion to how many things shared the cue. An idf falls by a logarithm, which is slower.
- **Only words are cues.** A person is reminded of a thing by another that means the same or was there at the time. Here a note that shares no word with a text is not found by it. Its retrieval terms are words added beforehand for that reason, and what is tied to it by use is found through [LLMEMORY-2](../../LLMEMORY-2/SPEC.md).
