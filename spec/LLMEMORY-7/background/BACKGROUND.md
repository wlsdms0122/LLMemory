# Where LLMEMORY-7 comes from

What is known of human memory, and of evidence, that [LLMEMORY-7](../SPEC.md) is modeled on, and where it parts from it. Nothing here is a rule or shows that a rule is right. That the query before counts a quarter, and that it helps at all, rests on the measurements in the spec's [Notes](../SPEC.md#notes).

## What it is like

**A sum over cues.** In ACT-R what is most active is what is remembered, and the activation of a memory is a sum over what is attended to: each cue adds its own weight times how strongly it is tied to that memory ([Anderson, Reder and Lebiere, 1996](https://doi.org/10.1006/cogp.1996.0007)). S is such a sum, with stems for cues.

**A context that carries over.** In the temporal context model the context a memory is cued by is a share of the context before it and what has come in since ([Howard and Kahana, 2002](https://doi.org/10.1006/jmps.2001.1388)). The query before is that share cut off after one step. More than one query before, among the spec's [alternatives](../SPEC.md#alternatives-considered), is the share carried on.

**Evidence that adds.** BM25 stands for the log odds that a document is relevant, with the terms taken to be independent of one another once it is known whether it is ([Robertson and Zaragoza, 2009](https://doi.org/10.1561/1500000019)), and independent evidence adds in log odds. Read so, a says how far what was asked before is evidence of what is wanted now. BM25 only approximates those odds, so this is a reason for the sum and no proof of it.

## Where it parts

- **Attention is not shared out.** ACT-R has a limited amount of it to divide among the cues. Here what the query before counts for is not taken from this one.
- **The context does not fade.** Here the query before counts the same until G, and nothing after.
- **The context brings nothing to mind by itself.** In a person it can. Here only what this query matches is answered with, so that a text nothing matches is answered with nothing.
- **It lasts longer than priming does.** Priming in its common sense, a word made easier to recognize by a related one, is mostly gone within seconds or after one word in between ([Meade, Hutchison and Rand, 2010](https://doi.org/10.1016/j.jml.2009.11.009)). It lends no support to a G of minutes.
