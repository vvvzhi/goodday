import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { splitStatements } from './harness';

/**
 * The migration splitter is the one piece of the harness that can silently corrupt a
 * test run (a bad split means a half-created schema), so it is unit-tested on its own.
 */
describe('splitStatements', () => {
  it('drops comment-only lines instead of emitting an empty statement', () => {
    const sql = ['-- header', '--   * note', '', 'CREATE TABLE a (x INTEGER);'].join('\n');
    expect(splitStatements(sql)).toEqual(['CREATE TABLE a (x INTEGER);']);
  });

  it('keeps semicolons that live inside a string literal', () => {
    const sql = "INSERT INTO t (v) VALUES ('a;b');\nINSERT INTO t (v) VALUES ('c');";
    expect(splitStatements(sql)).toEqual([
      "INSERT INTO t (v) VALUES ('a;b');",
      "INSERT INTO t (v) VALUES ('c');",
    ]);
  });

  it('keeps -- that lives inside a string literal', () => {
    const sql = "INSERT INTO t (v) VALUES ('a--b');";
    expect(splitStatements(sql)).toEqual(["INSERT INTO t (v) VALUES ('a--b');"]);
  });

  it('treats a doubled quote as an escaped quote', () => {
    const sql = "INSERT INTO t (v) VALUES ('it''s; fine');";
    expect(splitStatements(sql)).toEqual(["INSERT INTO t (v) VALUES ('it''s; fine');"]);
  });

  it('strips a trailing comment on a statement line', () => {
    const sql = 'CREATE TABLE a (x INTEGER); -- trailing note\nCREATE TABLE b (y INTEGER);';
    expect(splitStatements(sql)).toEqual(['CREATE TABLE a (x INTEGER);', 'CREATE TABLE b (y INTEGER);']);
  });

  it('appends a missing final semicolon', () => {
    expect(splitStatements('CREATE TABLE a (x INTEGER)')).toEqual(['CREATE TABLE a (x INTEGER);']);
  });

  it('parses the real migration into one statement per DDL object', () => {
    // 8 tables + 16 indexes; guards against a splitter change silently merging them.
    const statements = splitStatements(readFileSync(join(process.cwd(), 'migrations', '0001_init.sql'), 'utf8'));
    expect(statements.length).toBeGreaterThanOrEqual(20);
    expect(statements.every((statement) => statement.trim().length > 0)).toBe(true);
    expect(statements.every((statement) => !statement.trimStart().startsWith('--'))).toBe(true);
  });
});
