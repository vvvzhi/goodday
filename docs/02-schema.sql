-- =============================================================================
-- GoodDay — D1 schema v1  (design artifact; copy to backend/migrations/0001_init.sql)
-- Target: Cloudflare D1 (SQLite). Single-writer, per-user monotonic `rev`.
--
-- Conventions
--   * Every time column is UTC epoch milliseconds in an INTEGER column (`*_at`, `*_utc`).
--     Wall-clock semantics live in a sibling IANA `timezone` TEXT column.
--   * All-day events keep their date form in `all_day_start_date` / `all_day_end_date`
--     ('YYYY-MM-DD', end exclusive) so DST never shifts them.
--   * Rows are NEVER hard-deleted. Delete = set `deleted_at` + bump `rev`
--     (tombstones are pruned by cron after 180 days).
--   * Every synced table carries `rev` and has INDEX (user_id, rev) — the single
--     entry point for incremental pull.
--   * No FOREIGN KEY on synced tables: ops may legitimately arrive out of order
--     (event before its calendar, override before its master). Referential
--     integrity is validated in the push handler, not by the engine.
--     Only system tables (devices) reference users.
--   * No triggers. No AUTOINCREMENT. No server-side RRULE expansion.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- users — account + per-user revision allocator
-- -----------------------------------------------------------------------------
CREATE TABLE users (
  id                TEXT    PRIMARY KEY,              -- uuidv7, client- or server-generated
  email             TEXT    NOT NULL,                 -- always lowercased (app-level)
  password_hash     TEXT    NOT NULL,                 -- base64(PBKDF2-SHA256)
  password_salt     TEXT    NOT NULL,                 -- base64, 16 random bytes
  kdf               TEXT    NOT NULL DEFAULT 'PBKDF2-SHA256',
  kdf_iterations    INTEGER NOT NULL DEFAULT 310000,
  display_name      TEXT,
  default_timezone  TEXT    NOT NULL DEFAULT 'UTC',   -- IANA, used for new events only
  rev_counter       INTEGER NOT NULL DEFAULT 0,       -- per-user monotonic rev allocator
  min_retained_rev  INTEGER NOT NULL DEFAULT 0,       -- oldest rev still available for pull
  created_at        INTEGER NOT NULL,
  updated_at        INTEGER NOT NULL,
  CHECK (rev_counter >= 0),
  CHECK (min_retained_rev >= 0),
  CHECK (length(email) <= 320)
);

CREATE UNIQUE INDEX ux_users_email ON users (email);

-- -----------------------------------------------------------------------------
-- devices — hard cap: 3 active devices per account (LRU eviction on login).
-- -----------------------------------------------------------------------------
CREATE TABLE devices (
  id                 TEXT    PRIMARY KEY,             -- uuidv7, generated on client at first login
  user_id            TEXT    NOT NULL REFERENCES users (id),
  name               TEXT    NOT NULL,                -- user editable, e.g. "Office PC"
  platform           TEXT    NOT NULL,                -- 'windows' | 'android'
  app_version        TEXT,
  -- Refresh token is an opaque 32-byte random string. Only its SHA-256 hex digest
  -- is stored (never the token itself, never in KV). Rotation overwrites the hash.
  refresh_token_hash TEXT,
  refresh_expires_at INTEGER,
  last_seen_at       INTEGER NOT NULL,
  revoked_at         INTEGER,                         -- non-null = device kicked out
  created_at         INTEGER NOT NULL,
  updated_at         INTEGER NOT NULL,
  CHECK (platform IN ('windows', 'android')),
  CHECK (length(name) <= 64),
  CHECK (length(app_version) <= 32),
  CHECK (refresh_token_hash IS NULL OR length(refresh_token_hash) = 64)
);

-- NOTE: no UNIQUE(user_id, platform). The cap is "3 active devices" and eviction is
-- LRU with a same-platform preference (see contract §6). A platform unique index
-- would break the legitimate case of replacing a phone while the old row is still
-- un-revoked, or running a second desktop as the 3rd slot; D1 has no partial
-- "count <= N" constraint anyway, so the cap lives in the login handler.
CREATE INDEX ix_devices_user_last_seen ON devices (user_id, last_seen_at);
CREATE INDEX ix_devices_refresh_hash ON devices (refresh_token_hash);

-- -----------------------------------------------------------------------------
-- calendars
-- -----------------------------------------------------------------------------
CREATE TABLE calendars (
  id          TEXT    PRIMARY KEY,
  user_id     TEXT    NOT NULL,
  name        TEXT    NOT NULL,
  color       TEXT    NOT NULL,                       -- '#RRGGBB'
  sort_order  INTEGER NOT NULL DEFAULT 0,
  is_visible  INTEGER NOT NULL DEFAULT 1,
  is_default  INTEGER NOT NULL DEFAULT 0,
  deleted_at  INTEGER,
  rev         INTEGER NOT NULL,
  created_at  INTEGER NOT NULL,
  updated_at  INTEGER NOT NULL,
  CHECK (length(name) <= 120),
  CHECK (length(color) = 7),
  CHECK (is_visible IN (0, 1)),
  CHECK (is_default IN (0, 1)),
  CHECK (rev > 0)
);

CREATE INDEX ix_calendars_user_rev ON calendars (user_id, rev);
-- At most one default calendar per user (survives tombstones).
CREATE UNIQUE INDEX ux_calendars_default
  ON calendars (user_id) WHERE is_default = 1 AND deleted_at IS NULL;

-- -----------------------------------------------------------------------------
-- events — single events AND recurring masters share this table.
--   rrule IS NULL          -> one-off event
--   rrule IS NOT NULL      -> RFC5545 RRULE only (no DTSTART, no EXDATE), anchor = timezone
-- -----------------------------------------------------------------------------
CREATE TABLE events (
  id                TEXT    PRIMARY KEY,
  user_id           TEXT    NOT NULL,
  calendar_id       TEXT    NOT NULL,

  title             TEXT    NOT NULL DEFAULT '',
  description       TEXT,
  location          TEXT,

  -- Instant form (authoritative for timed events, and for sorting/indexing all-day ones)
  start_utc         INTEGER NOT NULL,
  end_utc           INTEGER NOT NULL,
  timezone          TEXT    NOT NULL,                 -- IANA, DTSTART anchor for recurrence

  -- All-day form: date is the truth, UTC columns are only a derived range for queries
  is_all_day        INTEGER NOT NULL DEFAULT 0,
  all_day_start_date TEXT,                            -- 'YYYY-MM-DD'
  all_day_end_date   TEXT,                            -- 'YYYY-MM-DD', exclusive

  -- Recurrence: RFC5545 RRULE string, e.g. 'FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20261231T235959Z'
  rrule             TEXT,

  -- Tag assignment as a JSON array of tag ids ('["0192...","0192..."]').
  -- Rationale: assignment is part of the event document; a join table would need a
  -- third synced entity and tombstone semantics for zero query benefit on device.
  tag_ids           TEXT    NOT NULL DEFAULT '[]',

  -- Reminder config, JSON array: [{"id":"...","minutesBefore":10,"enabled":true}]
  -- Never sent anywhere: scheduling is 100% local on device.
  reminders         TEXT    NOT NULL DEFAULT '[]',

  status            TEXT    NOT NULL DEFAULT 'confirmed', -- 'confirmed' | 'tentative' | 'cancelled'

  deleted_at        INTEGER,
  rev               INTEGER NOT NULL,
  created_at        INTEGER NOT NULL,
  updated_at        INTEGER NOT NULL,

  CHECK (length(title) <= 500),
  CHECK (length(timezone) BETWEEN 1 AND 64),
  CHECK (length(timezone) >= 3 AND timezone NOT LIKE '% %'),  -- cheap IANA smell test
  CHECK (is_all_day IN (0, 1)),
  CHECK (status IN ('confirmed', 'tentative', 'cancelled')),
  CHECK (end_utc >= start_utc),
  -- Guard rail for the 10ms CPU budget: bounded RRULE payload with a valid prefix.
  -- (Semantic whitelist — FREQ=SECONDLY/MINUTELY, COUNT>5000 — lives in rrule-guard.ts,
  --  because SQLite has no regex and we refuse to run per-row parsing in the Worker.)
  CHECK (rrule IS NULL OR (rrule LIKE 'FREQ=%' AND length(rrule) BETWEEN 6 AND 512)),
  -- All-day events must carry their date form.
  CHECK (is_all_day = 0 OR (all_day_start_date IS NOT NULL AND all_day_end_date IS NOT NULL)),
  CHECK (all_day_start_date IS NULL OR length(all_day_start_date) = 10),
  CHECK (all_day_end_date   IS NULL OR length(all_day_end_date)   = 10),
  CHECK (reminders IS NULL OR length(reminders) <= 2048),
  CHECK (tag_ids IS NULL OR length(tag_ids) <= 1024),
  CHECK (rev > 0)
);

CREATE INDEX ix_events_user_rev ON events (user_id, rev);
CREATE INDEX ix_events_user_calendar_start ON events (user_id, calendar_id, start_utc);
CREATE INDEX ix_events_user_range ON events (user_id, start_utc, end_utc);
-- Recurring masters never removed by the tombstone sweep until their overrides are gone.
CREATE INDEX ix_events_user_recurring ON events (user_id, updated_at) WHERE rrule IS NOT NULL;

-- -----------------------------------------------------------------------------
-- event_overrides — per-occurrence exceptions of a recurring master.
--   (event_id, occurrence_start_utc) is the business key: at most one override per occurrence.
--   kind='modified' -> full snapshot replacement (all display fields filled)
--   kind='deleted'  -> EXDATE equivalent (snapshot fields NULL)
--   Soft-deleting an override row restores the master-generated occurrence.
-- -----------------------------------------------------------------------------
CREATE TABLE event_overrides (
  id                    TEXT    PRIMARY KEY,
  user_id               TEXT    NOT NULL,
  event_id              TEXT    NOT NULL,             -- master event id
  occurrence_start_utc  INTEGER NOT NULL,             -- RFC5545 RECURRENCE-ID
  kind                  TEXT    NOT NULL,             -- 'modified' | 'deleted'

  -- Snapshot (only for kind='modified')
  title                 TEXT,
  description           TEXT,
  location              TEXT,
  start_utc             INTEGER,
  end_utc               INTEGER,
  timezone              TEXT,
  is_all_day            INTEGER NOT NULL DEFAULT 0,
  all_day_start_date    TEXT,
  all_day_end_date      TEXT,
  reminders             TEXT,

  deleted_at            INTEGER,
  rev                   INTEGER NOT NULL,
  created_at            INTEGER NOT NULL,
  updated_at            INTEGER NOT NULL,

  CHECK (kind IN ('modified', 'deleted')),
  CHECK (is_all_day IN (0, 1)),
  CHECK (title IS NULL OR length(title) <= 500),
  -- A 'modified' override must be renderable on its own (full snapshot).
  CHECK (
    kind = 'deleted'
    OR (start_utc IS NOT NULL AND end_utc IS NOT NULL AND timezone IS NOT NULL
        AND title IS NOT NULL AND end_utc >= start_utc)
  ),
  CHECK (reminders IS NULL OR length(reminders) <= 2048),
  CHECK (rev > 0)
);

CREATE UNIQUE INDEX ux_overrides_occurrence
  ON event_overrides (user_id, event_id, occurrence_start_utc);
CREATE INDEX ix_overrides_user_rev ON event_overrides (user_id, rev);
CREATE INDEX ix_overrides_event ON event_overrides (event_id, occurrence_start_utc);

-- -----------------------------------------------------------------------------
-- tags — tag *definitions*. Assignment lives in events.tag_ids.
-- -----------------------------------------------------------------------------
CREATE TABLE tags (
  id          TEXT    PRIMARY KEY,
  user_id     TEXT    NOT NULL,
  name        TEXT    NOT NULL,
  color       TEXT    NOT NULL,                       -- '#RRGGBB'
  deleted_at  INTEGER,
  rev         INTEGER NOT NULL,
  created_at  INTEGER NOT NULL,
  updated_at  INTEGER NOT NULL,
  CHECK (length(name) BETWEEN 1 AND 40),
  CHECK (length(color) = 7),
  CHECK (rev > 0)
);

CREATE INDEX ix_tags_user_rev ON tags (user_id, rev);
-- Tag names are unique among live tags only, so a deleted name can be reused.
CREATE UNIQUE INDEX ux_tags_name ON tags (user_id, name) WHERE deleted_at IS NULL;

-- -----------------------------------------------------------------------------
-- change_log — append-only feed that IS the pull source of truth.
--   One row per changed (entity, id) per revision; written in the SAME batch as
--   the entity row (they can never diverge).
--   Why a log instead of a 4-table UNION scan: pull becomes a single index range
--   scan on (user_id, rev), pagination is exact, and "no more data -> same
--   cursor" is trivial. Cost is +1 row per op, well inside the 100k/day budget
--   (3 rows/op total -> ~33k ops/day).
--   retention: 180 days (same as tombstones), purged by cron.
-- -----------------------------------------------------------------------------
CREATE TABLE change_log (
  user_id    TEXT    NOT NULL,
  rev        INTEGER NOT NULL,                        -- same value as the entity row's rev
  entity     TEXT    NOT NULL,                        -- 'calendar'|'event'|'event_override'|'tag'
  entity_id  TEXT    NOT NULL,
  op         TEXT    NOT NULL,                        -- 'upsert'|'delete'
  created_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, rev),                         -- covers the pull range scan
  CHECK (entity IN ('calendar', 'event', 'event_override', 'tag')),
  CHECK (op IN ('upsert', 'delete')),
  CHECK (rev > 0)
);

CREATE INDEX ix_change_log_created_at ON change_log (created_at);

-- -----------------------------------------------------------------------------
-- applied_ops — idempotency log for push (clientOpId). 30-day retention.
-- -----------------------------------------------------------------------------
CREATE TABLE applied_ops (
  user_id      TEXT    NOT NULL,
  client_op_id TEXT    NOT NULL,
  rev          INTEGER NOT NULL,                      -- rev assigned to the original op
  result_json  TEXT    NOT NULL,                      -- exact per-op result, replayed verbatim
  applied_at   INTEGER NOT NULL,
  PRIMARY KEY (user_id, client_op_id),
  CHECK (length(client_op_id) BETWEEN 8 AND 64)
);

CREATE INDEX ix_applied_ops_applied_at ON applied_ops (applied_at);

-- =============================================================================
-- Reference queries (not part of the migration; documented here as the contract
-- the Worker must implement). All are O(page), no loops in JS.
-- =============================================================================

-- (1) Allocate a rev range for this push. n = number of rows about to be written.
--     UPDATE users SET rev_counter = rev_counter + :n WHERE id = :uid RETURNING rev_counter;
--     start_rev = returned - :n + 1 ; end_rev = returned
--     A failed batch burns the range — harmless, rev only needs to be monotonic+unique.

-- (2) Incremental pull page — single index range scan on change_log.
--     SELECT rev, entity, entity_id, op FROM change_log
--       WHERE user_id = ?1 AND rev > ?2 ORDER BY rev LIMIT ?3;
--     -> then one detail query per entity present in the page (IN (...)), 4 queries max.
--     -> 墓碑行（op='delete'）不回表，data 直接为 null。
--     -> 同一实体在一个窗口内被改多次会出现多行；客户端按 rev 升序回放即可。

-- (3) Cursor guard: if :since < users.min_retained_rev -> 409 cursor_too_old.

-- (4) Push write set for one op (ALL statements in a single db.batch()):
--     rev = next allocated value
--     a) entity row: INSERT ... ON CONFLICT(id) DO UPDATE SET ... , rev = :rev, updated_at = :now
--        (or UPDATE ... SET deleted_at = :now, rev = :rev for op='delete')
--     b) INSERT INTO change_log (user_id, rev, entity, entity_id, op, created_at) VALUES (...)
--     c) INSERT INTO applied_ops (user_id, client_op_id, rev, result_json, applied_at) VALUES (...)
--     Cascade example — deleting a recurring master with 3 overrides writes 4 entity
--     rows + 4 change_log rows + 1 applied_ops row = 9 rows, still 1 batch.

-- (5) Retention sweep (cron, daily 04:00 UTC):
--     :cutoff180d = now - 180d ; :cutoff30d = now - 30d
--     max_rev_180d = (SELECT COALESCE(MAX(rev), 0) FROM change_log WHERE created_at < :cutoff180d);
--
--     DELETE FROM change_log     WHERE created_at < :cutoff180d;
--     DELETE FROM event_overrides WHERE deleted_at IS NOT NULL AND deleted_at < :cutoff180d;
--     DELETE FROM events          WHERE deleted_at IS NOT NULL AND deleted_at < :cutoff180d
--                                   AND id NOT IN (SELECT event_id FROM event_overrides);
--     DELETE FROM calendars       WHERE deleted_at IS NOT NULL AND deleted_at < :cutoff180d;
--     DELETE FROM tags            WHERE deleted_at IS NOT NULL AND deleted_at < :cutoff180d;
--     DELETE FROM applied_ops      WHERE applied_at < :cutoff30d;
--
--     UPDATE users SET min_retained_rev = MAX(min_retained_rev, :max_rev_180d) WHERE id = :uid;
--     (must run AFTER the change_log delete, same batch, so a client can never be told
--      "your cursor is fine" while the rows behind it are already gone)
