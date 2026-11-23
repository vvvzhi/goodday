-- GoodDay D1 schema v1
-- Mirrors docs/02-schema.sql (design source of truth). DDL only: the reference
-- queries live in the design doc, not in the migration.
--
-- Conventions
--   * every instant is UTC epoch milliseconds in an INTEGER column
--   * wall-clock semantics live in a sibling IANA `timezone` TEXT column
--   * all-day events keep 'YYYY-MM-DD' dates (end exclusive)
--   * rows are never hard-deleted: delete sets `deleted_at` and bumps `rev`
--   * every synced table carries `rev` and INDEX (user_id, rev)
--   * no FOREIGN KEY on synced tables (ops may arrive out of order)

CREATE TABLE users (
  id                TEXT    PRIMARY KEY,
  email             TEXT    NOT NULL,
  password_hash     TEXT    NOT NULL,
  password_salt     TEXT    NOT NULL,
  kdf               TEXT    NOT NULL DEFAULT 'PBKDF2-SHA256',
  kdf_iterations    INTEGER NOT NULL DEFAULT 310000,
  display_name      TEXT,
  default_timezone  TEXT    NOT NULL DEFAULT 'UTC',
  rev_counter       INTEGER NOT NULL DEFAULT 0,
  min_retained_rev  INTEGER NOT NULL DEFAULT 0,
  created_at        INTEGER NOT NULL,
  updated_at        INTEGER NOT NULL,
  CHECK (rev_counter >= 0),
  CHECK (min_retained_rev >= 0),
  CHECK (length(email) <= 320)
);

CREATE UNIQUE INDEX ux_users_email ON users (email);

CREATE TABLE devices (
  id                 TEXT    PRIMARY KEY,
  user_id            TEXT    NOT NULL REFERENCES users (id),
  name               TEXT    NOT NULL,
  platform           TEXT    NOT NULL,
  app_version        TEXT,
  refresh_token_hash TEXT,
  refresh_expires_at INTEGER,
  last_seen_at       INTEGER NOT NULL,
  revoked_at         INTEGER,
  created_at         INTEGER NOT NULL,
  updated_at         INTEGER NOT NULL,
  CHECK (platform IN ('windows', 'android')),
  CHECK (length(name) <= 64),
  CHECK (length(app_version) <= 32),
  CHECK (refresh_token_hash IS NULL OR length(refresh_token_hash) = 64)
);

CREATE INDEX ix_devices_user_last_seen ON devices (user_id, last_seen_at);
CREATE INDEX ix_devices_refresh_hash ON devices (refresh_token_hash);

CREATE TABLE calendars (
  id          TEXT    PRIMARY KEY,
  user_id     TEXT    NOT NULL,
  name        TEXT    NOT NULL,
  color       TEXT    NOT NULL,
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
CREATE UNIQUE INDEX ux_calendars_default
  ON calendars (user_id) WHERE is_default = 1 AND deleted_at IS NULL;

CREATE TABLE events (
  id                 TEXT    PRIMARY KEY,
  user_id            TEXT    NOT NULL,
  calendar_id        TEXT    NOT NULL,
  title              TEXT    NOT NULL DEFAULT '',
  description        TEXT,
  location           TEXT,
  start_utc          INTEGER NOT NULL,
  end_utc            INTEGER NOT NULL,
  timezone           TEXT    NOT NULL,
  is_all_day         INTEGER NOT NULL DEFAULT 0,
  all_day_start_date TEXT,
  all_day_end_date   TEXT,
  rrule              TEXT,
  tag_ids            TEXT    NOT NULL DEFAULT '[]',
  reminders          TEXT    NOT NULL DEFAULT '[]',
  status             TEXT    NOT NULL DEFAULT 'confirmed',
  deleted_at         INTEGER,
  rev                INTEGER NOT NULL,
  created_at         INTEGER NOT NULL,
  updated_at         INTEGER NOT NULL,
  CHECK (length(title) <= 500),
  CHECK (length(timezone) >= 3 AND timezone NOT LIKE '% %'),
  CHECK (is_all_day IN (0, 1)),
  CHECK (status IN ('confirmed', 'tentative', 'cancelled')),
  CHECK (end_utc >= start_utc),
  CHECK (rrule IS NULL OR (rrule LIKE 'FREQ=%' AND length(rrule) BETWEEN 6 AND 512)),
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
CREATE INDEX ix_events_user_recurring ON events (user_id, updated_at) WHERE rrule IS NOT NULL;

CREATE TABLE event_overrides (
  id                    TEXT    PRIMARY KEY,
  user_id               TEXT    NOT NULL,
  event_id              TEXT    NOT NULL,
  occurrence_start_utc  INTEGER NOT NULL,
  kind                  TEXT    NOT NULL,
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

CREATE TABLE tags (
  id          TEXT    PRIMARY KEY,
  user_id     TEXT    NOT NULL,
  name        TEXT    NOT NULL,
  color       TEXT    NOT NULL,
  deleted_at  INTEGER,
  rev         INTEGER NOT NULL,
  created_at  INTEGER NOT NULL,
  updated_at  INTEGER NOT NULL,
  CHECK (length(name) BETWEEN 1 AND 40),
  CHECK (length(color) = 7),
  CHECK (rev > 0)
);

CREATE INDEX ix_tags_user_rev ON tags (user_id, rev);
CREATE UNIQUE INDEX ux_tags_name ON tags (user_id, name) WHERE deleted_at IS NULL;

CREATE TABLE change_log (
  user_id    TEXT    NOT NULL,
  rev        INTEGER NOT NULL,
  entity     TEXT    NOT NULL,
  entity_id  TEXT    NOT NULL,
  op         TEXT    NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, rev),
  CHECK (entity IN ('calendar', 'event', 'event_override', 'tag')),
  CHECK (op IN ('upsert', 'delete')),
  CHECK (rev > 0)
);

CREATE INDEX ix_change_log_created_at ON change_log (created_at);

CREATE TABLE applied_ops (
  user_id      TEXT    NOT NULL,
  client_op_id TEXT    NOT NULL,
  rev          INTEGER NOT NULL,
  result_json  TEXT    NOT NULL,
  applied_at   INTEGER NOT NULL,
  PRIMARY KEY (user_id, client_op_id),
  CHECK (length(client_op_id) BETWEEN 8 AND 64)
);

CREATE INDEX ix_applied_ops_applied_at ON applied_ops (applied_at);
