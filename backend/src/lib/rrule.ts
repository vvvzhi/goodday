export type RruleCheck = { ok: true } | { ok: false; reason: string };

const ALLOWED_KEYS = new Set([
  'FREQ',
  'INTERVAL',
  'COUNT',
  'UNTIL',
  'BYDAY',
  'BYMONTH',
  'BYMONTHDAY',
  'BYYEARDAY',
  'BYWEEKNO',
  'BYSETPOS',
  'BYHOUR',
  'BYMINUTE',
  'BYSECOND',
  'WKST',
]);

/** Deliberately rejected: sub-hourly frequencies explode the client-side expansion window. */
const FREQUENCIES = new Set(['DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY', 'HOURLY']);

const UNTIL_PATTERN = /^\d{8}T\d{6}Z$/;
const WEEKDAY_PATTERN = /^[+-]?\d{0,2}(MO|TU|WE|TH|FR|SA|SU)$/;

const MAX_PARTS = 20;

/**
 * Structural guard for a client-supplied RRULE. Runs in a single pass over at most
 * 20 tokens: no expansion, no date math, no server-side recurrence semantics.
 *
 * Total occurrence expansion is a client responsibility (window + 500 cap).
 */
export function checkRrule(rule: string): RruleCheck {
  if (rule.length < 6 || rule.length > 512) return { ok: false, reason: 'rrule_length' };
  if (/\s/.test(rule)) return { ok: false, reason: 'rrule_whitespace' };

  const upper = rule.toUpperCase();
  if (!upper.startsWith('FREQ=')) return { ok: false, reason: 'rrule_missing_freq' };

  const parts = upper.split(';');
  if (parts.length > MAX_PARTS) return { ok: false, reason: 'rrule_too_many_parts' };

  for (const part of parts) {
    const eq = part.indexOf('=');
    if (eq <= 0 || eq === part.length - 1) return { ok: false, reason: 'rrule_bad_part' };
    const name = part.slice(0, eq);
    const value = part.slice(eq + 1);
    if (!ALLOWED_KEYS.has(name)) return { ok: false, reason: `rrule_unknown_key:${name}` };
    if (value.length > 64) return { ok: false, reason: `rrule_value_too_long:${name}` };

    if (name === 'FREQ' && !FREQUENCIES.has(value)) return { ok: false, reason: 'rrule_freq_unsupported' };

    if (name === 'COUNT' || name === 'INTERVAL') {
      if (!/^\d+$/.test(value)) return { ok: false, reason: `rrule_bad_number:${name}` };
      const parsed = Number(value);
      if (name === 'COUNT' && parsed > 5000) return { ok: false, reason: 'rrule_count_too_large' };
      if (name === 'INTERVAL' && (parsed < 1 || parsed > 1000)) return { ok: false, reason: 'rrule_interval_out_of_range' };
    }

    if (name === 'UNTIL' && !UNTIL_PATTERN.test(value)) return { ok: false, reason: 'rrule_until_not_utc' };

    if (name === 'BYDAY') {
      const days = value.split(',');
      if (days.length > 7) return { ok: false, reason: 'rrule_byday_too_many' };
      for (const day of days) {
        if (!WEEKDAY_PATTERN.test(day)) return { ok: false, reason: 'rrule_bad_byday' };
      }
    }

    if (name === 'BYSETPOS') {
      for (const position of value.split(',')) {
        if (!/^-?\d{1,3}$/.test(position)) return { ok: false, reason: 'rrule_bad_bysetpos' };
      }
    }
  }

  return { ok: true };
}
