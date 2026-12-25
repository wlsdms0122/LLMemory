#!/usr/bin/env python3
"""Carry the record of retrievals of a database from before LLMEMORY-9 into one of its schema.

    tool/carry-record.py <old database> <new database>

The old database has it three times over: as events, whose payloads hold what was asked for as long as events are kept,
as activity windows, and as hits, one for each note of an answer. Here each retrieval becomes one row of `retrievals` with
its notes in `retrieval_notes`.

What the old database does not say is left NULL: the text of a question whose event is gone, the most linked notes it asked
for, whether it was an expression of the index when its event does not tell, and how much of a note a reading asked for and
got. Some of it is not carried at all, and what can be counted of that is printed:

- texts were cut at 200 characters, so one that long may not be whole
- a retrieval whose event is gone and that had no note has no row to be told from
- two of a kind in one window and second, with their events gone, become one
- the conditions on an axis, which is no more
- which note is now the one whose neighbors were asked for, when it was renamed since: it is taken for ended

An `id_map` in the old database (old_id, new_id) gives the notes that were readdressed since. The ids they had then stay.
"""

import json
import sqlite3
import sys

KINDS = {"search": "search", "related": "related", "neighbors": "neighbors", "get": "read"}
SHOWN = {("search", "hit"): "matched", ("related", "hit"): "matched", ("search", "expand"): "linked",
         ("related", "expand"): "linked", ("neighbors", "hit"): "neighbor", ("get", "hit"): "opened"}


def compact(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def question(payload):
    """The columns of a question or a reading that its event still tells: text, is_expression, conditions."""
    command, stems = payload.get("cmd"), payload.get("stems")
    # An expression was logged with no stems, and so was a text that has none.
    is_text = 0 if stems else None

    if command == "search":
        conditions = {key: payload[key] for key in ("limit", "tags", "include_stale") if key in payload}
        conditions["exclude_tags"] = payload.get("exclude_tags") or []
        return payload.get("query"), is_text, compact(conditions)

    if command == "related":
        return payload.get("text"), 0, None

    return None, None, None


def main(old_path, new_path):
    old = sqlite3.connect(f"file:{old_path}?mode=ro", uri=True)
    new = sqlite3.connect(new_path)
    new.execute("PRAGMA foreign_keys = ON")
    tables = {name for (name,) in old.execute("SELECT name FROM sqlite_master WHERE type = 'table'")}
    moved = dict(old.execute("SELECT old_id, new_id FROM id_map")) if "id_map" in tables else {}
    has_ended = "note_ended" in {row[1] for row in old.execute("PRAGMA table_info(retrieval_hits)")}
    alive = {note_id for (note_id,) in new.execute("SELECT id FROM note_identities")}

    events = []
    for event_id, at, label, text in old.execute(
            "SELECT id, ts, session_id, payload FROM events WHERE kind = 'retrieval' ORDER BY id"):
        payload = json.loads(text)
        ids = [(note_id, "hit") for note_id in payload.get("hit_ids") or []]
        ids += [(note_id, "expand") for note_id in payload.get("expand_ids") or []]
        events.append((event_id, at, label, payload, ids))

    watermark = old.execute("SELECT value FROM meta WHERE key LIKE '%activation.derive_watermark'").fetchone()
    taken = int(watermark[0]) if watermark else 0
    late = [event for event in events if event[0] > taken]
    events = [event for event in events if event[0] <= taken]

    hits = list(old.execute(
        f"SELECT id, window_id, note_id, {'note_ended' if has_ended else '0'}, surfaced_at, cmd, surface_kind, used_signal, used_at"
        " FROM retrieval_hits ORDER BY id"))
    windows = list(old.execute("SELECT id, label, started_at, ended_at FROM activity_windows ORDER BY id"))

    # The hits of the events that are left are the last ones, in the order of the events.
    first = len(hits) - sum(len(event[4]) for event in events)
    if first < 0:
        sys.exit("the events name more notes than there are hits")

    retrievals = []  # (at, window, command, payload or None, hits, ids at the time)
    for hit in hits[:first]:
        last = retrievals[-1] if retrievals else None
        same = last and (last[1], last[0], last[2]) == (hit[1], hit[4], hit[5])
        if same and not (last[4][-1][6] == "expand" and hit[6] == "hit"):
            last[4].append(hit)
        else:
            retrievals.append((hit[4], hit[1], hit[5], None, [hit], None))

    place = first
    for event_id, at, label, payload, ids in events:
        own = hits[place:place + len(ids)]
        place += len(ids)
        if any((hit[4], hit[5], hit[6]) != (at, payload["cmd"], kind) for hit, (_, kind) in zip(own, ids)):
            sys.exit(f"the hits do not follow the events at event {event_id}")
        if own:
            window = own[0][1]
        else:
            spanning = [row[0] for row in windows if row[1] == label and row[2] <= at <= row[3]]
            if not spanning:
                sys.exit(f"no activity window holds event {event_id}")
            window = spanning[-1]
        retrievals.append((at, window, payload["cmd"], payload, own, [note_id for note_id, _ in ids]))

    # The events that no window had taken yet go into the windows they would have been given.
    gap = old.execute("SELECT value FROM genome WHERE gene_id = 'activation.window_gap_sec'").fetchone()
    gap = gap[0] if gap else 900
    ends = {row[0]: [row[1], row[3]] for row in windows}
    for event_id, at, label, payload, ids in late:
        window = max((end, key) for key, (name, end) in [(0, (label, -1))] + list(ends.items()) if name == label)[1]
        if not window or at - ends[window][1] > gap:
            window = max(ends, default=0) + 1
            ends[window] = [label, at]
        ends[window][1] = max(ends[window][1], at)
        own = [(None, window, note_id, 0, at, payload["cmd"], kind, None, None) for note_id, kind in ids]
        retrievals.append((at, window, payload["cmd"], payload, own, [note_id for note_id, _ in ids]))

    def known(note_id):
        return moved.get(note_id, note_id)

    with new:
        new.executemany("INSERT INTO activity_windows (id, label, ended_at) VALUES (?, ?, ?)",
                        [(key, label, end) for key, (label, end) in sorted(ends.items())])

        for at, window, command, payload, own, then in retrievals:
            text, is_expression, conditions = question(payload) if payload else (None, None, None)
            retrieval_id = new.execute(
                "INSERT INTO retrievals (window_id, at, kind, text, is_expression, conditions) VALUES (?, ?, ?, ?, ?, ?)",
                (window, at, KINDS[command], text, is_expression, conditions)).lastrowid
            anchor = payload.get("anchor") if payload else None

            if anchor:
                current = known(anchor)
                new.execute("INSERT INTO retrieval_notes (retrieval_id, role, recorded_id, note_id, last_id) VALUES (?, 'anchor', ?, ?, ?)",
                            (retrieval_id, anchor, *((current, None) if current in alive else (None, current))))

            opened = {}
            for index, (_, _, note_id, ended, _, _, kind, signal, used_at) in enumerate(own):
                current = known(note_id)
                if command == "get":
                    # A note that was asked for twice was opened once.
                    if current in opened:
                        if signal:
                            new.execute("UPDATE retrieval_notes SET used_signal = ?, used_at = ? WHERE id = ?", (signal, used_at, opened[current]))
                        continue
                lives = not ended and current in alive
                opened[current] = new.execute(
                    "INSERT INTO retrieval_notes (retrieval_id, role, recorded_id, note_id, last_id, used_signal, used_at)"
                    " VALUES (?, ?, ?, ?, ?, ?, ?)",
                    (retrieval_id, SHOWN[command, kind], then[index] if then else note_id,
                     current if lives else None, None if lives else current, signal, used_at)).lastrowid

        new.execute("DELETE FROM meta WHERE key LIKE '%activation.derive_watermark'")

    cut = sum(len(row[3].get("query") or row[3].get("text") or "") >= 200 for row in retrievals if row[3])
    made = old.execute("SELECT SUM(query_count) FROM activity_windows").fetchone()[0] or 0
    print(f"{cut} text(s) may have been cut, and {made + len(late) - len(retrievals)} retrieval(s) left nothing to carry")
    print(f"carried {len(ends)} window(s) and {len(retrievals)} retrieval(s) from {len(hits)} hit(s) and {len(events) + len(late)} event(s)")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__.strip().splitlines()[2].strip())
    main(sys.argv[1], sys.argv[2])
