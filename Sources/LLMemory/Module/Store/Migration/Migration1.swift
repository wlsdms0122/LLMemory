//
//  Migration1.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import SQLiteKit

/// The baseline schema. The DDL keeps IF NOT EXISTS so a database that already has the tables but no record of the
/// migration only gains the record.
public struct Migration1: Migration {
    // MARK: - Property
    public let version = 1
    
    static let schema: String = #"""
-- Two tables say what a table about notes hangs on. What no file gives back hangs on note_identities, and what a file
-- says hangs on notes, so the second kind goes when the file is away and is written again when it is back. Either
-- follows a change of the id. Every time is in whole seconds since 1970.

-- note_identities: every id that something is kept under. A note whose file is away has one and no row in notes.
CREATE TABLE IF NOT EXISTS note_identities (
  id TEXT PRIMARY KEY
);

-- ── What the files say ──────────────────────────────────

-- notes: a note's front matter and the shape of its text. The id is its place, `a.b.c` for `cortex/a/b/c.md`.
CREATE TABLE IF NOT EXISTS notes (
  id TEXT PRIMARY KEY REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  title TEXT NOT NULL,
  summary TEXT,
  priority TEXT NOT NULL DEFAULT 'lazy' CHECK (priority IN ('eager','lazy')),
  -- When the file was last written.
  edited_at INTEGER NOT NULL DEFAULT 0,
  stale INTEGER NOT NULL DEFAULT 0 CHECK (stale IN (0,1)),
  -- The id of the template the note follows. One that follows a template is no candidate for upkeep, nor is a locked
  -- one.
  template TEXT,
  -- Whether only its user may change the note.
  locked INTEGER NOT NULL DEFAULT 0 CHECK (locked IN (0,1)),
  word_count INTEGER NOT NULL DEFAULT 0,
  section_count INTEGER NOT NULL DEFAULT 0,
  -- Of the whole file. Indexing passes over a file whose hash is this one.
  content_hash TEXT NOT NULL DEFAULT '',
  -- Whether the note is the copy a release planted.
  seed INTEGER NOT NULL DEFAULT 0 CHECK (seed IN (0,1))
);
CREATE INDEX IF NOT EXISTS idx_notes_priority ON notes(priority);
CREATE INDEX IF NOT EXISTS idx_notes_template ON notes(template);

-- tag_vocab: the tags there are. tag_aliases: the tag that an earlier name stands for, which no file says.
CREATE TABLE IF NOT EXISTS tag_vocab (
  tag TEXT PRIMARY KEY,
  created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS tag_aliases (
  alias TEXT PRIMARY KEY,
  canonical TEXT NOT NULL REFERENCES tag_vocab(tag) ON DELETE CASCADE,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_tag_aliases_canonical ON tag_aliases(canonical);

-- tags: the tags of a note as its file spells them, an earlier name among them.
CREATE TABLE IF NOT EXISTS tags (
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  tag TEXT NOT NULL REFERENCES tag_vocab(tag) ON DELETE RESTRICT,
  PRIMARY KEY (note_id, tag)
);
CREATE INDEX IF NOT EXISTS idx_tags_tag ON tags(tag);

-- note_extra: the fields of the front matter that LLMemory gives no meaning to.
CREATE TABLE IF NOT EXISTS note_extra (
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  key TEXT NOT NULL,
  value TEXT NOT NULL,
  PRIMARY KEY (note_id, key)
);

-- note_actions: the actions a note governs (LLMEMORY-4). An action is not a note, so it is no link.
CREATE TABLE IF NOT EXISTS note_actions (
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  action TEXT NOT NULL,
  PRIMARY KEY (note_id, action)
);
CREATE INDEX IF NOT EXISTS idx_note_actions_action ON note_actions(action);

-- note_entities: the entities a note names. How often the note was retrieved is in note_usage.
CREATE TABLE IF NOT EXISTS note_entities (
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  entity TEXT NOT NULL,
  PRIMARY KEY (note_id, entity)
);
CREATE INDEX IF NOT EXISTS idx_note_entities_entity ON note_entities(entity);

-- note_ref_markers: what the text of a note cites, whether or not a note has that id. The `reference` links are those
-- of them that name a note there is.
CREATE TABLE IF NOT EXISTS note_ref_markers (
  src TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  marker TEXT NOT NULL,
  PRIMARY KEY (src, marker)
);
CREATE INDEX IF NOT EXISTS idx_note_ref_markers_marker ON note_ref_markers(marker);

-- note_entries: what a note is searched as. One entry, whose section is '', holds the title, the summary, the whole
-- text and the terms that were accepted for the note, and each heading has one with the text up to the next heading.
CREATE TABLE IF NOT EXISTS note_entries (
  id INTEGER PRIMARY KEY,
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  section TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_note_entries_note ON note_entries(note_id);

-- notes_fts: the words of an entry, under its id. They go when it goes, since an id may be given again.
CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts USING fts5(
  title, summary, body, enrich,
  tokenize = 'unicode61 remove_diacritics 2'
);
CREATE TRIGGER IF NOT EXISTS note_entries_deleted AFTER DELETE ON note_entries BEGIN
  DELETE FROM notes_fts WHERE rowid = old.id;
END;

-- note_vectors: worked out from the links and the tags. When, and how long each is, is in meta.
CREATE TABLE IF NOT EXISTS note_vectors (
  note_id TEXT PRIMARY KEY REFERENCES notes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  -- Float32, little-endian.
  vec BLOB NOT NULL
);

-- ── What no file gives back ─────────────────────────────

-- note_usage: how often a note was in an answer, and when it was made.
CREATE TABLE IF NOT EXISTS note_usage (
  note_id TEXT PRIMARY KEY REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  hit_count INTEGER NOT NULL DEFAULT 0,
  last_retrieved_at INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL DEFAULT 0
);

-- note_reading_costs: the words that opening a note gave and the openings, both as they were at set_at. They fade from
-- then on (LLMEMORY-8).
CREATE TABLE IF NOT EXISTS note_reading_costs (
  note_id  TEXT PRIMARY KEY REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  words    REAL NOT NULL,
  openings REAL NOT NULL,
  set_at   INTEGER NOT NULL
);

-- note_source: what the files a note names as its source were when it named them. decl_hash is of the names and
-- source_hash of the contents, which tells a note that names others now from one whose sources changed.
CREATE TABLE IF NOT EXISTS note_source (
  note_id TEXT PRIMARY KEY REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  source_hash TEXT,
  source_stale INTEGER NOT NULL DEFAULT 0 CHECK (source_stale IN (0,1)),
  decl_hash TEXT
);
CREATE INDEX IF NOT EXISTS idx_note_source_stale ON note_source(source_stale);

-- note_links: LinkKind names the kinds. A link without a direction has the lesser id as its src. A learned one has the
-- strength it was last given and when, and its weight is worked out when it is asked for (LLMEMORY-1). An asserted one
-- has neither. provenance is whoever proposed it, by which a batch can be taken back.
CREATE TABLE IF NOT EXISTS note_links (
  src TEXT NOT NULL REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  dst TEXT NOT NULL REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  kind TEXT NOT NULL,
  strength REAL,
  strengthened_at INTEGER,
  created_at INTEGER NOT NULL,
  provenance TEXT,
  PRIMARY KEY (src, dst, kind),
  CHECK (src != dst),
  CHECK ((strength IS NULL) = (strengthened_at IS NULL))
);
CREATE INDEX IF NOT EXISTS idx_note_links_dst ON note_links(dst);

-- note_retrieval_terms: what a note is to be found by beside its own words: an `alias`, another name for what it is
-- about, or a `cue`, a question it answers. Only an active one is searched. A rejected one stays, and proposing it
-- again makes it pending with the provenance and the time of the new proposal.
CREATE TABLE IF NOT EXISTS note_retrieval_terms (
  note_id TEXT NOT NULL REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  kind TEXT NOT NULL,
  term TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','active','rejected')),
  provenance TEXT,
  reject_reason TEXT,
  created_at INTEGER NOT NULL,
  validated_at INTEGER,
  PRIMARY KEY (note_id, kind, term)
);
CREATE INDEX IF NOT EXISTS idx_nrt_pending ON note_retrieval_terms(created_at) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_nrt_provenance ON note_retrieval_terms(provenance);

-- note_lifecycle_events: what happened to a note, in order.
CREATE TABLE IF NOT EXISTS note_lifecycle_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  note_id TEXT NOT NULL REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  kind TEXT NOT NULL,
  reason TEXT,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_lifecycle_events_note ON note_lifecycle_events(note_id, created_at DESC);

-- ripple_flags: notes to look at again, and why. Raising a flag that is there counts it and opens it again.
CREATE TABLE IF NOT EXISTS ripple_flags (
  note_id TEXT NOT NULL REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  flag TEXT NOT NULL,
  reason TEXT,
  created_at INTEGER NOT NULL,
  last_flagged_at INTEGER NOT NULL,
  flag_count INTEGER NOT NULL DEFAULT 1,
  resolved_at INTEGER,
  PRIMARY KEY (note_id, flag)
);
CREATE INDEX IF NOT EXISTS idx_ripple_flags_unresolved ON ripple_flags(flag, resolved_at);

-- candidate_dismissals: findings about a note that were judged fine as they are. word_count and section_count are the
-- note's then, and one that has grown enough since is offered again. generation is the candidate_generation of meta
-- then.
CREATE TABLE IF NOT EXISTS candidate_dismissals (
  note_id TEXT NOT NULL REFERENCES note_identities(id) ON DELETE CASCADE ON UPDATE CASCADE,
  kind TEXT NOT NULL,
  dismiss_count INTEGER NOT NULL DEFAULT 1,
  word_count INTEGER NOT NULL DEFAULT 0,
  section_count INTEGER NOT NULL DEFAULT 0,
  generation INTEGER NOT NULL DEFAULT 0,
  reason TEXT,
  last_dismissed_at INTEGER NOT NULL,
  PRIMARY KEY (note_id, kind)
);

-- corpus_dismissals: the same of a finding that is about no one note, such as two tags spelled alike. target_key names
-- it.
CREATE TABLE IF NOT EXISTS corpus_dismissals (
  target_key TEXT NOT NULL,
  kind TEXT NOT NULL,
  dismiss_count INTEGER NOT NULL DEFAULT 1,
  generation INTEGER NOT NULL DEFAULT 0,
  reason TEXT,
  last_dismissed_at INTEGER NOT NULL,
  PRIMARY KEY (target_key, kind)
);

-- ── The record of retrievals (LLMEMORY-9) ───────────────

-- activity_windows: a window goes with everything in it.
CREATE TABLE IF NOT EXISTS activity_windows (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  -- The session label its retrievals carried. NULL is for those that carried none.
  label TEXT,
  -- When its last retrieval was made.
  ended_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_activity_windows_label ON activity_windows(label, ended_at);
CREATE INDEX IF NOT EXISTS idx_activity_windows_ended ON activity_windows(ended_at);

CREATE TABLE IF NOT EXISTS retrievals (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  window_id INTEGER NOT NULL REFERENCES activity_windows(id) ON DELETE CASCADE,
  at INTEGER NOT NULL,
  kind TEXT NOT NULL,
  -- Of a question: the whole text, whether it is an expression of the index, and what else was asked as a JSON object.
  text TEXT,
  is_expression INTEGER CHECK (is_expression IN (0,1)),
  conditions TEXT,
  -- Of a reading: how much was asked for, and the headings asked for as a JSON array.
  form TEXT,
  parts TEXT
);
CREATE INDEX IF NOT EXISTS idx_retrievals_window ON retrievals(window_id);
CREATE INDEX IF NOT EXISTS idx_retrievals_at ON retrievals(at);

-- retrieval_notes: the notes of a retrieval, in the order of their ids here.
CREATE TABLE IF NOT EXISTS retrieval_notes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  retrieval_id INTEGER NOT NULL REFERENCES retrievals(id) ON DELETE CASCADE,
  role TEXT NOT NULL,
  -- The id the note had then.
  recorded_id TEXT NOT NULL,
  -- The note under the id it has now. NULL once it has ended, and last_id is then the last id it had.
  note_id TEXT REFERENCES note_identities(id) ON DELETE SET NULL ON UPDATE CASCADE,
  last_id TEXT,
  -- How many words the opening gave.
  words INTEGER,
  -- What a caller said, which proves no use: `reported`, or `content_overlap` when the response repeats the note's
  -- words.
  used_signal TEXT CHECK (used_signal IN ('reported','content_overlap')),
  used_at INTEGER
);
CREATE INDEX IF NOT EXISTS idx_retrieval_notes_retrieval ON retrieval_notes(retrieval_id);
CREATE INDEX IF NOT EXISTS idx_retrieval_notes_note ON retrieval_notes(note_id);

-- ── The brain itself ────────────────────────────────────

-- events: what was written, kept up and reminded of, as JSON. EventKind names the kinds.
CREATE TABLE IF NOT EXISTS events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ts INTEGER NOT NULL,
  kind TEXT NOT NULL,
  session_id TEXT,
  payload TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_events_ts ON events(ts);
CREATE INDEX IF NOT EXISTS idx_events_session ON events(session_id);

-- genome: the parameters this brain has its own values for. Genes declares them, and one with no row here has its
-- default.
-- genome_events: every change of one, and why.
CREATE TABLE IF NOT EXISTS genome (
  gene_id TEXT PRIMARY KEY,
  value REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS genome_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  gene_id TEXT NOT NULL,
  old_value REAL,
  new_value REAL NOT NULL,
  cause TEXT NOT NULL,
  detail TEXT,
  ts INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_genome_events_gene ON genome_events(gene_id, ts);

-- meta: what there is one of.
CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT);
"""#
    
    // MARK: - Initializer
    public init() { }
    
    // MARK: - Public
    public func migrate(_ database: Database) throws {
        try database.execute(sql: Self.schema)
    }
    
    // MARK: - Private
}
