import { describe, expect, it } from 'vitest';
import { checkRrule } from '../src/lib/rrule';

describe('checkRrule', () => {
  it('accepts the rules the client generates', () => {
    const accepted = [
      'FREQ=DAILY',
      'FREQ=WEEKLY;BYDAY=MO,WE,FR',
      'FREQ=MONTHLY;INTERVAL=2;BYMONTHDAY=1,-1',
      'FREQ=YEARLY;BYMONTH=3;BYDAY=2SU',
      'FREQ=DAILY;COUNT=10',
      'FREQ=DAILY;UNTIL=20260101T000000Z',
      'FREQ=WEEKLY;WKST=SU;BYDAY=TU',
      'FREQ=HOURLY;INTERVAL=6',
      'freq=daily;count=3',
    ];
    for (const rule of accepted) {
      expect(checkRrule(rule), rule).toEqual({ ok: true });
    }
  });

  it('rejects structurally anything the client cannot expand', () => {
    const rejected: Array<[string, string]> = [
      ['FREQ=;COUNT=1', 'rrule_bad_part'],
      ['RRULE:FREQ=DAILY', 'rrule_missing_freq'],
      ['RRULE:FREQ=DAILY', 'rrule_missing_freq'],
      [' FREQ=DAILY', 'rrule_whitespace'],
      ['FREQ=DAILY;BYDAY=MO,', 'rrule_bad_byday'],
      ['FREQ=DAILY;UNTIL=2026-01-01', 'rrule_until_not_utc'],
      ['FREQ=DAILY;COUNT=999999', 'rrule_count_too_large'],
      ['FREQ=DAILY;COUNT=ten', 'rrule_bad_number:COUNT'],
      ['FREQ=DAILY;INTERVAL=0', 'rrule_interval_out_of_range'],
      ['FREQ=MINUTELY', 'rrule_freq_unsupported'],
      ['FREQ=DAILY;X-UNKNOWN=1', 'rrule_unknown_key:X-UNKNOWN'],
    ];
    for (const [rule, reason] of rejected) {
      expect(checkRrule(rule), rule).toEqual({ ok: false, reason });
    }
  });

  it('rejects over-long and over-wide rules', () => {
    expect(checkRrule('FREQ')).toEqual({ ok: false, reason: 'rrule_length' });
    expect(checkRrule(`FREQ=DAILY;${'B'.repeat(504)}`)).toEqual({ ok: false, reason: 'rrule_length' });
    const tooManyParts = ['FREQ=DAILY'];
    for (let i = 0; i < 20; i += 1) tooManyParts.push('INTERVAL=1');
    expect(checkRrule(tooManyParts.join(';'))).toEqual({ ok: false, reason: 'rrule_too_many_parts' });
  });

  it('never expands anything: 5000 occurrences cost the same as one', () => {
    const start = Date.now();
    for (let i = 0; i < 1000; i += 1) checkRrule('FREQ=DAILY;COUNT=5000;BYDAY=MO,TU,WE,TH,FR');
    expect(Date.now() - start).toBeLessThan(1000);
  });
});
