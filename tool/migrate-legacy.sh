#!/bin/bash
# Migrate a legacy v1 brain DB to the current v1 schema.
#
# The current v1 dropped ruleset/rule/note_meta, the axes table,
# notes.file_mtime/indexed_at, note_source.source_checked_at and five
# write-only meta stamps. `llmemory update` refuses a diverged legacy DB
# (schema-shape gate), so the move is done here:
# a fresh canonical DB is created by `llmemory init` (markdown reprojection),
# then every non-projection table — the semantic layer and history that exist
# only in the DB — is carried over from the old file.
#
#   tool/migrate-legacy.sh <bundle> [path-to-llmemory]
#
# All or nothing: the DB, cortex/ and README.md are copied to
# data/pre-migrate-<ts>/ before anything moves, and a run that fails puts them
# back. After a run that succeeds, tool/migrate-legacy.sh --undo <copy> does.
#
# CITATIONS=<file> says which citations are ones. `tone` may cite the note or name
# a property, and only a reader can tell, so for a one-word id, and for any id
# listed in AMBIGUOUS, every place it stands in backticks is a line of that file:
#
#   note|literal <tab> citing note <tab> cited id <tab> the text around it
#
# Places the file does not decide yet are added to it as `?`, and the run stops
# there with nothing touched.
set -euo pipefail

restore() {
  local copy="$1" root
  root="$(cd "$copy/../.." && pwd)"
  : "${root:?}"
  rm -f "$root"/data/memory.db "$root"/data/memory.db-wal "$root"/data/memory.db-shm
  cp -p "$copy/memory.db" "$root/data/memory.db"
  rm -rf "${root:?}/cortex"
  cp -Rp "$copy/cortex" "$root/cortex"
  [ ! -f "$copy/README.md" ] || cp -p "$copy/README.md" "$root/README.md"
  echo "put back as it was before the migration, from $copy" >&2
}

if [ "${1:-}" = "--undo" ]; then
  copy="${2:?usage: migrate-legacy.sh --undo <bundle>/data/pre-migrate-<ts>}"
  [ -f "$copy/memory.db" ] && [ -d "$copy/cortex" ] || { echo "not a copy to go back to: $copy" >&2; exit 1; }
  restore "$copy"
  exit 0
fi

ROOT="${1:?usage: migrate-legacy.sh <bundle> [path-to-llmemory]}"
LLMEMORY="${2:-llmemory}"
DB="$ROOT/data/memory.db"
STAMP="$(date +%Y%m%d-%H%M%S)"
LEGACY="$ROOT/data/memory.legacy-$STAMP.db"
COPY="$ROOT/data/pre-migrate-$STAMP"

[ -f "$DB" ] || { echo "no DB at $DB" >&2; exit 1; }
command -v sqlite3 >/dev/null || { echo "sqlite3 required" >&2; exit 1; }

# 0. Precheck, on the live DB, before anything is moved or created. Step 4 runs
#    `sqlite3 -bail` inside one transaction: a table or column this script reads
#    but the legacy DB lacks aborts it *late*, mid-carry-over, with the DB already
#    set aside. Names are cheap to compare up front — so compare them all and
#    report every miss at once, rather than discovering them one abort at a time.
python3 - "$DB" "$ROOT" <<'PY'
import os, re, sqlite3, sys

REQUIRED = {
    # notes.axis/path are the legacy shape itself — listing them here is what
    # makes a second run refuse instead of setting the DB aside and then failing
    # halfway through re-addressing a corpus that is already addressed.
    "notes": "id axis path title summary priority",
    "tag_vocab": "tag created_at",
    "tag_aliases": "alias canonical created_at",
    "note_usage": "note_id hit_count last_retrieved_at created_at",
    "note_source": "note_id source_hash source_stale decl_hash",
    "note_lifecycle_events": "id note_id kind reason created_at",
    "note_links": "src dst kind weight created_at last_activated_at provenance",
    "note_retrieval_terms": "note_id kind term status provenance reject_reason created_at validated_at",
    "entity_index": "entity note_id last_seen_at hit_count",
    "ripple_flags": "note_id flag reason created_at last_flagged_at flag_count resolved_at",
    "candidate_dismissals": "note_id kind dismiss_count word_count section_count generation reason last_dismissed_at",
    "corpus_dismissals": "target_key kind dismiss_count generation reason last_dismissed_at",
    "events": "id ts kind session_id payload",
    "activity_windows": "id started_at ended_at label query_count",
    "retrieval_hits": "id window_id note_id surfaced_at cmd surface_kind used_signal used_at",
    "genome": "gene_id value updated_at",
    "genome_events": "id gene_id old_value new_value cause detail ts",
    "meta": "key value",
}

# Read-only: the write lock is taken in step 1, and the promise printed below is
# "nothing was touched" — opening read-write could checkpoint a leftover WAL into
# the file before the backup exists.
db = sqlite3.connect(f"file:{sys.argv[1]}?mode=ro", uri=True)
root = sys.argv[2]
present = {row[0] for row in db.execute(
    "SELECT name FROM sqlite_master WHERE type = 'table'")}
missing = []

for table, columns in REQUIRED.items():
    if table not in present:
        missing.append(f"  table {table} — missing entirely")
        continue

    have = {row[1] for row in db.execute(f"PRAGMA table_info({table})")}
    absent = [column for column in columns.split() if column not in have]

    if absent:
        missing.append(f"  table {table} — missing column(s): {', '.join(absent)}")

if missing:
    print("this DB cannot be carried over as-is:", file=sys.stderr)
    print("\n".join(missing), file=sys.stderr)
    print("\nnothing was touched. The carry-over reads these columns by name;\n"
          "reconcile the shape (or trim the script) before rerunning.\n"
          "If notes.axis/path are the only misses, this brain is already migrated.",
          file=sys.stderr)
    sys.exit(1)

# note_meta retired with no successor table — its rows would vanish silently.
# The values belong in frontmatter now, and step 3 reprojects frontmatter into
# note_extra, so the move has to happen in the *files* before this runs. It cannot
# be done with `set_frontmatter`: the old binary refuses custom keys, and the new
# one writes the file and then dies reprojecting into a note_extra this DB does
# not have yet. So the instruction is a line of markdown, which any editor can add.
KEY_OK = re.compile(r"^[A-Za-z_]\w*$")

if "note_meta" in present:
    rows = list(db.execute(
        "SELECT note_id, namespace, key, value FROM note_meta ORDER BY note_id, namespace, key"))

    if rows and not os.environ.get("ALLOW_NOTE_META_LOSS"):
        paths = dict(db.execute("SELECT id, path FROM notes"))
        # (note, key) is the frontmatter identity; note_meta's is (note, namespace,
        # key). Two namespaces sharing a key on one note would collide into a single
        # line, so those are named, not silently folded into one.
        by_note_key = {}

        for note_id, namespace, key, value in rows:
            by_note_key.setdefault((note_id, key), []).append((namespace, value))

        writable, blocked = [], []

        for note_id, namespace, key, value in rows:
            reason = None

            if len(by_note_key[(note_id, key)]) > 1:
                reason = f"key '{key}' appears under {len(by_note_key[(note_id, key)])} namespaces"
            elif not KEY_OK.match(key):
                reason = f"key '{key}' is not a frontmatter key ([A-Za-z_]\\w*)"
            elif "\n" in value or not value.strip():
                reason = "value is empty or spans lines"
            elif note_id not in paths:
                reason = "no note row — the file it belonged to is gone"

            (blocked if reason else writable).append(
                (note_id, namespace, key, value, reason))

        print(f"note_meta still holds {len(rows)} row(s), and this migration drops the table.",
              file=sys.stderr)
        print("The values live in frontmatter now. Add these lines to the notes"
              " (inside the --- block), then rerun:\n", file=sys.stderr)

        for note_id, namespace, key, value, _ in writable:
            print(f"  {os.path.join(root, paths[note_id])}", file=sys.stderr)
            print(f"      {key}: {value}        # was note_meta {namespace}/{key}",
                  file=sys.stderr)

        if blocked:
            print("\nThese cannot become one frontmatter line as they stand —"
                  " decide each by hand:", file=sys.stderr)

            for note_id, namespace, key, value, reason in blocked:
                print(f"  {note_id} {namespace}/{key} = {value!r} — {reason}", file=sys.stderr)

        print("\nnothing was touched. Rerun once note_meta is empty, or set\n"
              "ALLOW_NOTE_META_LOSS=1 to discard these values on purpose.", file=sys.stderr)
        sys.exit(1)

db.close()
PY

# 0.5. Decide the citations that a name alone does not, before anything moves.
python3 - "$DB" "$ROOT" "${CITATIONS:-}" "${AMBIGUOUS:-}" <<'PY'
import os, re, sqlite3, sys

db_path, root, decisions_path, listed = sys.argv[1:5]
db = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
notes = dict(db.execute("SELECT id, path FROM notes"))
ambiguous = {note_id for note_id in notes if "-" not in note_id} | (set(listed.split()) & set(notes))
decided, undecided = {}, []

if decisions_path and os.path.exists(decisions_path):
    for line in open(decisions_path, encoding="utf-8").read().splitlines():
        verdict, *place = line.split("\t")
        if verdict in ("note", "literal"):
            decided[tuple(place)] = verdict

for note_id, path in sorted(notes.items()):
    file = os.path.join(root, path)
    if not os.path.exists(file):
        continue

    text = open(file, encoding="utf-8").read()

    for match in re.finditer(r"`([a-z0-9][a-z0-9-]*)`", text):
        if match.group(1) in ambiguous:
            around = text[max(0, match.start() - 40):match.end() + 40]
            place = (note_id, match.group(1), re.sub(r"\s", " ", around))
            if place not in decided and place not in undecided:
                undecided.append(place)

if undecided:
    if decisions_path:
        with open(decisions_path, "a", encoding="utf-8") as file:
            file.writelines("\t".join(("?",) + place) + "\n" for place in undecided)

    print(f"{len(undecided)} place(s) may cite a note or may just use the word. "
          + (f"Decide each in {decisions_path}" if decisions_path else "Set CITATIONS=<file> to list them")
          + ", then rerun. Nothing was touched.", file=sys.stderr)
    sys.exit(1)
PY

# 1+2. Under llmemory's own write lock (data/.write.lock, flock — taken via
#    python/fcntl since macOS ships no flock(1)): checkpoint the WAL into the
#    main file, copy everything the run changes, and set the old file aside. Moving the
#    DB under a live writer would orphan its WAL — the lock refuses that race.
#    The lock is released before init below, which takes it itself; after the
#    mv a concurrent llmemory fails loudly on the missing DB instead of
#    corrupting anything.
python3 - "$ROOT/data/.write.lock" "$DB" "$LEGACY" "$COPY" "$ROOT" <<'PY'
import fcntl, os, shutil, sqlite3, sys
lock_path, db_path, legacy_path, copy_path, root = sys.argv[1:6]
lock = open(lock_path, "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(f"another llmemory process holds {lock_path} — stop it first")
source = sqlite3.connect(db_path)
source.execute("PRAGMA wal_checkpoint(TRUNCATE)")
os.makedirs(copy_path)
shutil.copytree(os.path.join(root, "cortex"), os.path.join(copy_path, "cortex"), symlinks=True)
if os.path.exists(os.path.join(root, "README.md")):
    shutil.copy2(os.path.join(root, "README.md"), copy_path)
backup = sqlite3.connect(os.path.join(copy_path, "memory.db"))
with backup:
    source.backup(backup)
backup.close()
source.close()
os.rename(db_path, legacy_path)
for suffix in ("-wal", "-shm"):
    try: os.remove(db_path + suffix)
    except FileNotFoundError: pass
PY

# A signal ends the run through the same door as a failure.
trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM
trap 'status=$?; if [ $status -ne 0 ]; then rm -f "$LEGACY" "$LEGACY"-wal "$LEGACY"-shm; restore "$COPY"; fi' EXIT

# 2.5. Re-address the corpus. The id is the address now — `a.b.c` is the file
#    a/b/c.md — so every note's id absorbs the axis it used to sit in, and the
#    date tail that used to *derive* a YYYY/MM path becomes part of the address
#    instead. The files are the truth, so this rewrites them (and every citation
#    of an old id) before init reprojects; the mapping is left in the legacy DB
#    as id_map, which step 4 joins against so the carried-over history follows
#    its notes.
python3 - "$LEGACY" "$ROOT" "${CITATIONS:-}" <<'PY'
import os, re, sqlite3, sys

legacy_path, root, decisions_path = sys.argv[1:4]
db = sqlite3.connect(legacy_path)
rows = list(db.execute("SELECT id, axis, path FROM notes ORDER BY id"))
DATE_TAIL = re.compile(r"^(.*?)-(\d{2})(\d{2})\d{2}(?:-\d+)?$")
LABEL = re.compile(r"^[a-z0-9][a-z0-9-]*$")

# Candidate addresses first, so a collision can be seen before anything moves.
# Two notes in one month whose stems match once the tail is dropped would land
# on the same address; those keep their tail rather than being renamed apart by
# a counter, because the tail is the thing that told them apart.
proposed = {}

for note_id, axis, path in rows:
    # `.innate` was a system path; `innate` is an ordinary branch. The dot goes
    # and nothing else about it is special — it becomes the first label the same
    # way every other axis does.
    branch = "innate" if axis in ("innate", ".innate") else axis
    prefix = [branch]
    tail = DATE_TAIL.match(note_id)

    if tail:
        stem, year, month = tail.group(1), "20" + tail.group(2), tail.group(3)
        proposed[note_id] = (prefix + [year, month, stem], prefix + [year, month, note_id])
    else:
        proposed[note_id] = (prefix + [note_id], None)

taken = {}

for note_id, (short, full) in proposed.items():
    taken.setdefault(".".join(short), []).append(note_id)

mapping, kept_tail, invalid = {}, [], []

for note_id, (short, full) in proposed.items():
    labels = short if (len(taken[".".join(short)]) == 1 or full is None) else full

    if labels is not short:
        kept_tail.append(note_id)

    bad = [label for label in labels if not LABEL.match(label)]

    if bad:
        invalid.append(f"  {note_id} — label(s) {', '.join(bad)} are not [a-z0-9][a-z0-9-]*")

    mapping[note_id] = ".".join(labels)

if invalid:
    print("these notes cannot be given an address as they stand:", file=sys.stderr)
    print("\n".join(invalid), file=sys.stderr)
    print("\nRename them (or their axis) and rerun.", file=sys.stderr)
    sys.exit(1)

collisions = [new for new, olds in
              {v: [k for k in mapping if mapping[k] == v] for v in set(mapping.values())}.items()
              if len(olds) > 1]

if collisions:
    print("two notes want the same address: " + ", ".join(sorted(collisions)), file=sys.stderr)
    sys.exit(1)

def file_for(new_id):
    return os.path.join(root, "cortex", *new_id.split("."))+ ".md"

literals = set()

if decisions_path:
    for line in open(decisions_path, encoding="utf-8").read().splitlines():
        verdict, *place = line.split("\t")
        if verdict == "literal":
            literals.add(tuple(place))

ID = r"[a-z0-9][a-z0-9-]*"

def readdress(text, note_id):
    """Every citation of an old id in a note, and every id handed to a command, under its new one."""
    def cite(match):
        old = match.group(1)
        around = re.sub(r"\s", " ", text[max(0, match.start() - 40):match.end() + 40])
        if old not in mapping or (note_id, old, around) in literals:
            return match.group(0)
        return f"`{mapping[old]}`"

    def command(match):
        return match.group(1) + re.sub(ID, lambda word: mapping.get(word.group(0), word.group(0)), match.group(2))

    text = re.sub(rf"`({ID})`", cite, text)
    text = re.sub(rf"\[\[({ID})\]\]",
                  lambda match: f"[[{mapping.get(match.group(1), match.group(1))}]]", text)
    return re.sub(rf"(\bquery get |\bquery neighbors --id )((?:{ID} )*{ID})(?=[ `\n]|$)", command, text)

# Move, and stop writing the address down. Where the file sits is the id now, so
# the frontmatter `id:` and `axis:` lines are both removed rather than rewritten
# — a note that also spelled its own id would be carrying a second copy of a fact
# the filesystem already holds.
moved = rewritten = 0

for note_id, axis, path in rows:
    source = os.path.join(root, path)
    destination = file_for(mapping[note_id])

    if not os.path.exists(source):
        print(f"  skipped {note_id}: no file at {path}", file=sys.stderr)
        continue

    text = open(source, encoding="utf-8").read()
    # There is no alias table, so an id that is not rewritten here is a reference
    # that simply breaks. This goes first: the decisions name the text as it was.
    readdressed = readdress(text, note_id)
    rewritten += readdressed != text
    lines = readdressed.split("\n")
    out = []
    # Only between the opening --- and its close. A body line that begins with
    # "id:" (a YAML example, a spec snippet) is prose, and the original is
    # deleted right after this write — there is no second chance to notice.
    in_frontmatter = False
    seen_frontmatter = False

    for index, line in enumerate(lines):
        if line == "---" and not seen_frontmatter:
            if not in_frontmatter and index == 0:
                in_frontmatter = True
            elif in_frontmatter:
                in_frontmatter, seen_frontmatter = False, True

            out.append(line)
            continue

        if in_frontmatter and (line.startswith("id:") or line.startswith("axis:")):
            continue
        else:
            out.append(line)

    os.makedirs(os.path.dirname(destination), exist_ok=True)
    open(destination, "w", encoding="utf-8").write("\n".join(out))

    if os.path.abspath(destination) != os.path.abspath(source):
        os.remove(source)

    moved += 1

# The reserved directory the seeds sat in is empty now.
reserved = os.path.join(root, "cortex", ".innate")
if os.path.isdir(reserved) and not os.listdir(reserved):
    os.rmdir(reserved)

db.execute("CREATE TABLE IF NOT EXISTS id_map (old_id TEXT PRIMARY KEY, new_id TEXT NOT NULL)")
db.execute("DELETE FROM id_map")
db.executemany("INSERT INTO id_map (old_id, new_id) VALUES (?, ?)", sorted(mapping.items()))
db.commit()
db.close()

print(f"re-addressed {moved} note(s); rewrote citations in {rewritten} file(s)")

if kept_tail:
    print("kept the date tail (address would have collided without it): "
          + ", ".join(sorted(kept_tail)))
PY

# 3. Fresh canonical DB + markdown reprojection (notes/tags/entities/fts/ref markers).
#    `--no-seed` because the corpus already holds the previous release's copies
#    and step 6 restates them. Planting here would mean deciding their provenance
#    twice, in the step whose job is reprojection rather than seeding.
"$LLMEMORY" init --no-seed --home "$ROOT"

# 4. Carry the non-projection state over. Ordering respects FKs
#    (vocab before aliases, notes exist before every note_id FK,
#    windows before hits). Projection tables are NOT copied — the
#    reprojection in step 3 is their truth. -bail: one failed statement
#    must roll the whole transaction back, never half-commit.
sqlite3 -bail "$DB" <<SQL
ATTACH DATABASE '$LEGACY' AS old;
PRAGMA foreign_keys = ON;
BEGIN;

-- vocabulary: preserve created_at and authored aliases (no REPLACE — a vocab
-- delete would trip the tags(tag) RESTRICT FK)
INSERT OR IGNORE INTO tag_vocab (tag, created_at)
  SELECT tag, created_at FROM old.tag_vocab;
UPDATE tag_vocab SET created_at = (
  SELECT created_at FROM old.tag_vocab WHERE old.tag_vocab.tag = tag_vocab.tag
) WHERE tag IN (SELECT tag FROM old.tag_vocab);
INSERT OR REPLACE INTO tag_aliases (alias, canonical, created_at)
  SELECT alias, canonical, created_at FROM old.tag_aliases;

-- engram dynamics
INSERT OR REPLACE INTO note_usage (note_id, hit_count, last_retrieved_at, created_at)
  SELECT m.new_id, u.hit_count, u.last_retrieved_at, u.created_at
  FROM old.note_usage u JOIN old.id_map m ON m.old_id = u.note_id
  WHERE m.new_id IN (SELECT id FROM notes);

-- source drift observations (source_checked_at is gone on purpose)
INSERT OR REPLACE INTO note_source (note_id, source_hash, source_stale, decl_hash)
  SELECT m.new_id, s.source_hash, s.source_stale, s.decl_hash
  FROM old.note_source s JOIN old.id_map m ON m.old_id = s.note_id
  WHERE m.new_id IN (SELECT id FROM notes);

-- lifecycle history
INSERT INTO note_lifecycle_events (note_id, kind, reason, created_at)
  SELECT m.new_id, e.kind, e.reason, e.created_at
  FROM old.note_lifecycle_events e JOIN old.id_map m ON m.old_id = e.note_id
  WHERE m.new_id IN (SELECT id FROM notes)
  ORDER BY e.id;

-- links. References are reprojected from the text. A legacy cooccur weight says
-- the pair was once shown together, which is not evidence, so none is carried:
-- the first learning pass earns them again from the activity windows below. An
-- assoc link comes over as the proposal it began as, however far being shown
-- together had raised it.
INSERT OR IGNORE INTO note_links (src, dst, kind, strength, strengthened_at, created_at, provenance)
  SELECT MIN(ms.new_id, md.new_id), MAX(ms.new_id, md.new_id), l.kind,
         -ln(1 - MIN(l.weight, 0.485)), l.last_activated_at, l.created_at, l.provenance
  FROM old.note_links l
  JOIN old.id_map ms ON ms.old_id = l.src
  JOIN old.id_map md ON md.old_id = l.dst
  WHERE l.kind = 'assoc'
    AND ms.new_id IN (SELECT id FROM notes) AND md.new_id IN (SELECT id FROM notes);
INSERT OR IGNORE INTO note_links (src, dst, kind, created_at, provenance)
  SELECT CASE WHEN l.kind = 'sibling' THEN MIN(ms.new_id, md.new_id) ELSE ms.new_id END,
         CASE WHEN l.kind = 'sibling' THEN MAX(ms.new_id, md.new_id) ELSE md.new_id END,
         l.kind, l.created_at, l.provenance
  FROM old.note_links l
  JOIN old.id_map ms ON ms.old_id = l.src
  JOIN old.id_map md ON md.old_id = l.dst
  WHERE l.kind NOT IN ('assoc', 'cooccur')
    AND ms.new_id IN (SELECT id FROM notes) AND md.new_id IN (SELECT id FROM notes);

-- retrieval terms (alias/cue)
INSERT OR REPLACE INTO note_retrieval_terms
  (note_id, kind, term, status, provenance, reject_reason, created_at, validated_at)
  SELECT m.new_id, t.kind, t.term, t.status, t.provenance, t.reject_reason, t.created_at, t.validated_at
  FROM old.note_retrieval_terms t JOIN old.id_map m ON m.old_id = t.note_id
  WHERE m.new_id IN (SELECT id FROM notes);

-- The notes were indexed before their terms were here. A note is indexed again only when its file changes.
UPDATE notes_fts
  SET enrich = (SELECT group_concat(term, char(10))
                FROM (SELECT term FROM note_retrieval_terms t
                      WHERE t.note_id = notes_fts.id AND t.status = 'active'
                      ORDER BY t.kind, t.term))
  WHERE section = '' AND id IN (SELECT note_id FROM note_retrieval_terms WHERE status = 'active');

-- entity recall counts (rows for reprojected entities get their history back)
INSERT OR REPLACE INTO entity_index (entity, note_id, last_seen_at, hit_count)
  SELECT e.entity, m.new_id, e.last_seen_at, e.hit_count
  FROM old.entity_index e JOIN old.id_map m ON m.old_id = e.note_id
  WHERE m.new_id IN (SELECT id FROM notes);

-- drift queue + habituation
INSERT OR REPLACE INTO ripple_flags
  (note_id, flag, reason, created_at, last_flagged_at, flag_count, resolved_at)
  SELECT m.new_id, r.flag, r.reason, r.created_at, r.last_flagged_at, r.flag_count, r.resolved_at
  FROM old.ripple_flags r JOIN old.id_map m ON m.old_id = r.note_id
  WHERE m.new_id IN (SELECT id FROM notes);
INSERT OR REPLACE INTO candidate_dismissals
  (note_id, kind, dismiss_count, word_count, section_count, generation, reason, last_dismissed_at)
  SELECT m.new_id, d.kind, d.dismiss_count, d.word_count, d.section_count, d.generation, d.reason, d.last_dismissed_at
  FROM old.candidate_dismissals d JOIN old.id_map m ON m.old_id = d.note_id
  WHERE m.new_id IN (SELECT id FROM notes);
INSERT OR REPLACE INTO corpus_dismissals
  (target_key, kind, dismiss_count, generation, reason, last_dismissed_at)
  SELECT target_key, kind, dismiss_count, generation, reason, last_dismissed_at
  FROM old.corpus_dismissals;

-- event trace + activation substrate (ids preserved: retrieval_hits FK windows)
INSERT INTO events (id, ts, kind, session_id, payload)
  SELECT id, ts, kind, session_id, payload FROM old.events ORDER BY id;
INSERT INTO activity_windows (id, started_at, ended_at, label, query_count)
  SELECT id, started_at, ended_at, label, query_count FROM old.activity_windows ORDER BY id;
-- hits keep every row: a hit on a note that has since gone is still a hit, and
-- the id it names is rewritten only when the note is one we re-addressed.
INSERT INTO retrieval_hits (id, window_id, note_id, surfaced_at, cmd, surface_kind, used_signal, used_at)
  SELECT h.id, h.window_id, COALESCE(m.new_id, h.note_id), h.surfaced_at, h.cmd,
         h.surface_kind, h.used_signal, h.used_at
  FROM old.retrieval_hits h LEFT JOIN old.id_map m ON m.old_id = h.note_id
  ORDER BY h.id;

-- epigenome
INSERT OR REPLACE INTO genome (gene_id, value, updated_at)
  SELECT gene_id, value, updated_at FROM old.genome;
INSERT INTO genome_events (id, gene_id, old_value, new_value, cause, detail, ts)
  SELECT id, gene_id, old_value, new_value, cause, detail, ts FROM old.genome_events ORDER BY id;

-- KV: everything except the retired write-only stamps
INSERT OR REPLACE INTO meta (key, value)
  SELECT key, value FROM old.meta
  WHERE key NOT IN ('note_count', 'last_build_at',
                    'last_consolidation_at', 'last_consolidation_note_count',
                    'vectors.model');

COMMIT;
DETACH DATABASE old;
SQL

# 4.5. Retrieval events name notes inside their payload. The ones no activity
#    window has taken up yet are still to be learned from, and under the old ids
#    they would name nothing.
python3 - "$DB" "$LEGACY" <<'PY'
import json, sqlite3, sys

mapping = dict(sqlite3.connect(sys.argv[2]).execute("SELECT old_id, new_id FROM id_map"))
db = sqlite3.connect(sys.argv[1])
readdressed = 0

for event_id, payload in list(db.execute("SELECT id, payload FROM events WHERE kind = 'retrieval'")):
    try:
        fields = json.loads(payload)
    except ValueError:
        continue

    for key in ("hit_ids", "expand_ids"):
        if isinstance(fields.get(key), list):
            fields[key] = [mapping.get(note_id, note_id) for note_id in fields[key]]

    if fields.get("anchor") in mapping:
        fields["anchor"] = mapping[fields["anchor"]]

    after = json.dumps(fields, ensure_ascii=False, sort_keys=True, separators=(",", ":"))

    if after != payload:
        db.execute("UPDATE events SET payload = ? WHERE id = ?", (after, event_id))
        readdressed += 1

db.commit()
print(f"re-addressed the notes named in {readdressed} event(s)")
PY

# 4.6. Prove the carry-over — old/new row counts side by side, before the first
#    index pass derives more activity windows from the events. A shortfall is
#    legitimate only for note_id-guarded tables whose notes no longer project.
echo "carried rows (old -> new):"
for t in note_usage note_source note_lifecycle_events note_retrieval_terms \
         entity_index ripple_flags candidate_dismissals corpus_dismissals events \
         activity_windows retrieval_hits genome genome_events tag_vocab tag_aliases; do
  o=$(sqlite3 -bail "$LEGACY" "SELECT COUNT(*) FROM $t")
  n=$(sqlite3 -bail "$DB" "SELECT COUNT(*) FROM $t")
  flag=""; [ "$o" != "$n" ] && flag="  <- CHECK"
  printf '  %-24s %6s -> %-6s%s\n' "$t" "$o" "$n" "$flag"
done

terms=$(sqlite3 -bail "$DB" "SELECT COUNT(DISTINCT note_id) FROM note_retrieval_terms WHERE status = 'active'")
indexed=$(sqlite3 -bail "$DB" "SELECT COUNT(*) FROM notes_fts WHERE enrich <> ''")
flag=""; [ "$terms" != "$indexed" ] && flag="  <- CHECK"
printf '  %-24s %6s -> %-6s%s\n' "notes found by terms" "$terms" "$indexed" "$flag"

# 5. The manual the old version kept in the brain describes the old version.
rm -f "$ROOT/README.md"

# 6. Restate the seeded notes.
#    `--force` is correct here and only here. The seeded notes carried over from
#    the legacy corpus predate the `seed: true` mark, so `update` would see them
#    as authored notes holding a seed address and refuse. They are not: the old
#    world kept them in a reserved `.innate/` directory nothing else could write
#    to, so their provenance is known from where they came from. This is the one
#    moment that fact is still available.
"$LLMEMORY" update --force --home "$ROOT"

# 7. Learn the links from the carried-over record and build the vectors on them.
"$LLMEMORY" consolidate integrate --home "$ROOT"

echo "links (asserted ones carried or reprojected, learned ones earned from the record):"
sqlite3 -bail "$DB" "SELECT '  ' || kind || '  ' || COUNT(*) FROM note_links GROUP BY kind"

echo "migrated. To go back: tool/migrate-legacy.sh --undo $COPY"
