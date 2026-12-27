#!/usr/bin/env node
// ARSENAL-195 pinned error-message contract tests (no server, no token needed).
// Run: node scripts/questimus.test.js  (or: npm test)
//
// Two layers:
//  1. unit: the pure helpers (planDateFlags / resolveDateFlag / equalsDateFlag /
//     hasDateFlag / firstServerError) — message bytes, exit-2 setting, matrices.
//  2. spawn: the CLI itself on validation-only invocations — pinned stderr
//     strings + exit 2, proving the messages reach users through real argv.
import test from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  planDateFlags,
  resolveDateFlag,
  equalsDateFlag,
  hasDateFlag,
  firstServerError,
  mdToHtml,
  parseArgs,
  validateInvocation,
  cmdPlan,
} from "./questimus.js";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const CLI = path.join(HERE, "questimus.js");

// capture console.error + process.exitCode writes of one call, then restore
function capture(fn) {
  const orig = console.error;
  const origCode = process.exitCode;
  const out = [];
  console.error = (...a) => out.push(a.join(" "));
  try {
    const r = fn();
    return { result: r, errs: out, exitCode: process.exitCode, restore: () => { console.error = orig; process.exitCode = origCode; } };
  } catch (e) {
    console.error = orig;
    process.exitCode = origCode;
    throw e;
  }
}
function run(...args) {
  return new Promise((resolve) => {
    try {
      execFile(process.execPath, [CLI, ...args], { cwd: path.dirname(CLI) }, (err, stdout, stderr) => {
        resolve({ code: err ? err.code : 0, stdout, stderr });
      });
    } catch (e) {
      resolve({ code: e.code }); // sandbox deny: spawn EPERM surfaces synchronously
    }
  });
}
// The DSH sandbox denies child spawns with piped stdio (EPERM) in confined
// modes; the spawn layer then degrades to the always-on live battery instead.
const SPAWN_BLOCKED = ["EPERM", -4048].includes((await run("bogus")).code);

// ---------- 1. unit ----------

test("resolveDateFlag: valid date", () => {
  assert.deepEqual(resolveDateFlag("start-date", "2026-09-20", "create"), { date: "2026-09-20" });
  assert.deepEqual(resolveDateFlag("due-date", "2026-09-20", "update"), { date: "2026-09-20" });
});

test("resolveDateFlag: bare flag -> pinned value-required message, exit 2", () => {
  const { result, errs, exitCode, restore } = capture(() => resolveDateFlag("start-date", true, "update"));
  assert.deepEqual(result, { failed: true });
  assert.equal(exitCode, 2);
  assert.deepEqual(errs, ['--start-date requires a date value - try --start-date 2026-09-20 or --start-date "" on update to clear']);
  restore();
});

test("resolveDateFlag: empty string clears on update only", () => {
  assert.deepEqual(resolveDateFlag("due-date", "", "update"), { clear: true });
  const c = capture(() => resolveDateFlag("due-date", "", "create"));
  assert.deepEqual(c.result, { failed: true });
  assert.equal(c.exitCode, 2);
  assert.deepEqual(c.errs, ['--due-date "" cannot clear at creation - omit the flag to leave it unset']);
  c.restore();
});

test("resolveDateFlag: invalid format and impossible calendars rejected", () => {
  for (const bad of ["not-a-date", "2026-13-01", "2026-02-30", "2026-2-01", "20260920"]) {
    const c = capture(() => resolveDateFlag("start-date", bad, "create"));
    assert.deepEqual(c.result, { failed: true }, bad);
    assert.equal(c.exitCode, 2, bad);
    assert.deepEqual(c.errs, [`--start-date expects a date in YYYY-MM-DD format - got "${bad}"`], bad);
    c.restore();
  }
});

test("equalsDateFlag / hasDateFlag matrix", () => {
  assert.equal(equalsDateFlag({}), null);
  assert.equal(equalsDateFlag({ startDate: "x" }), null);
  assert.equal(equalsDateFlag({ ["startDate=2026-04-01"]: true }), "start-date");
  assert.equal(equalsDateFlag({ ["dueDate=2026-04-01"]: true }), "due-date");
  assert.equal(hasDateFlag({ startDate: "2026-04-01" }), true);
  assert.equal(hasDateFlag({ dueDate: "2026-04-01" }), true);
  assert.equal(hasDateFlag({ ["startDate=2026-04-01"]: true }), true); // B1 regression guard
  assert.equal(hasDateFlag({}), false);
});

test("planDateFlags: no flags -> null; equals-form -> pinned message + exit 2", () => {
  assert.equal(planDateFlags({}, "create"), null);
  const c = capture(() => planDateFlags({ ["dueDate=2026-04-01"]: true }, "create"));
  assert.equal(c.result, "failed");
  assert.deepEqual(c.errs, ['--due-date=... is not supported - use the space form: --due-date 2026-09-20']);
  assert.equal(c.exitCode, 2);
  c.restore();
});

test("planDateFlags: create ordering refused before any API call", () => {
  const c = capture(() => planDateFlags({ startDate: "2026-05-01", dueDate: "2026-04-01" }, "create"));
  assert.equal(c.result, "failed");
  assert.deepEqual(c.errs, ["start_date (2026-05-01) cannot be after target_date (2026-04-01)"]);
  assert.equal(c.exitCode, 2);
  c.restore();
  const ok = planDateFlags({ startDate: "2026-04-01", dueDate: "2026-05-01" }, "create");
  assert.equal(ok.failed, undefined);
  assert.deepEqual(ok.sd, { date: "2026-04-01" });
  assert.deepEqual(ok.dd, { date: "2026-05-01" });
});

test("planDateFlags: update mode does no ordering check (resolved later against current dates)", () => {
  const p = planDateFlags({ startDate: "2026-09-01", dueDate: "2026-01-01" }, "update");
  assert.notEqual(p, "failed"); // no client-side refusal without current state
  assert.deepEqual(p.sd, { date: "2026-09-01" });
  assert.deepEqual(p.dd, { date: "2026-01-01" });
});

test("planDateFlags: mixed flags (space + equals) always hit the equals rejection first", () => {
  const c = capture(() => planDateFlags({ startDate: "2026-04-01", ["dueDate=2026-05-01"]: true }, "update"));
  assert.equal(c.result, "failed");
  assert.deepEqual(c.errs, ['--due-date=... is not supported - use the space form: --due-date 2026-09-20']);
  c.restore();
});

test("firstServerError: string / array / detail-object shapes + non-JSON passthrough", () => {
  assert.equal(firstServerError('HTTP 400: {"field":["msg one","msg two"]}'), "msg one");
  assert.equal(firstServerError('HTTP 400: {"detail":"plain"}'), "plain");
  assert.equal(firstServerError('HTTP 400: {"detail":[{"type":"value_error","msg":"date is bad","loc":["body","start_date"]}]}'), "date is bad");
  assert.equal(firstServerError('HTTP 400: not json at all'), 'not json at all');
  assert.equal(firstServerError('HTTP 500: {"x":"y"}'), 'HTTP 500: {"x":"y"}');
});

// ---------- 2. spawn (real CLI argv, no server/token) ----------

const PIN = {
  invalid: (flag, value) => `--${flag} expects a date in YYYY-MM-DD format - got "${value}"`,
  bare: (flag) => `--${flag} requires a date value - try --${flag} 2026-09-20 or --${flag} "" on update to clear`,
  equals: (flag) => `--${flag}=... is not supported - use the space form: --${flag} 2026-09-20`,
  createClear: (flag) => `--${flag} "" cannot clear at creation - omit the flag to leave it unset`,
};

test("spawn create: invalid format -> pinned message, exit 2, no token read", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--start-date", "2026-13-01");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.invalid("start-date", "2026-13-01").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn create: impossible calendar date -> pinned message, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--due-date", "2026-02-30");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.invalid("due-date", "2026-02-30").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn create: bare flag -> pinned message, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--start-date");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.bare("start-date").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn create: equals-form -> pinned message, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--due-date=2026-04-01");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.equals("due-date").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn create: empty-string clear is a usage error, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--start-date", "");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.createClear("start-date").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn create: empty-string clear on parent is a usage error, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--parent", "");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /--parent "" cannot clear at creation - omit the flag to leave it unset/);
});

test("spawn create: resolved start after due refused client-side, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("create", "--name", "T", "--start-date", "2026-05-01", "--due-date", "2026-04-01");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /start_date \(2026-05-01\) cannot be after target_date \(2026-04-01\)/);
});

test("spawn update: invalid format -> pinned message, exit 2 (resolveId never reached)", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("update", "ARSENAL-7", "--due-date", "nope");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.invalid("due-date", "nope").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn update: equals-form -> pinned message, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("update", "ARSENAL-7", "--start-date=2026-04-01");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.equals("start-date").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn update: bare flag -> pinned message, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("update", "ARSENAL-7", "--due-date");
  assert.equal(r.code, 2);
  assert.match(r.stderr, new RegExp(PIN.bare("due-date").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
});

test("spawn: unknown command -> usage banner, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("bogus");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /Usage: node questimus\.js/);
});

// ---------- 3. ARSENAL-144 additions (converter, state join, strict validation) ----------

test("mdToHtml: lone asterisks in two code spans stay literal (no cross-span pairing)", () => {
  const html = mdToHtml("a `*` and b `*` c");
  assert.doesNotMatch(html, /<em>/);
  assert.equal(html.match(/<code>\*<\/code>/g).length, 2);
});

test("mdToHtml: bold adjacent to code keeps both; code content untouched", () => {
  assert.equal(mdToHtml("**bold** and `c*d`"), "<p><strong>bold</strong> and <code>c*d</code></p>");
});

test("mdToHtml: pipe tables pin (ARSENAL-144 #31 — tables are implemented, not flattened)", () => {
  const html = mdToHtml("| a | b |\n|---|---|\n| 1 | 2 |");
  assert.equal(html, "<table><tbody>\n<tr><td>a</td><td>b</td></tr>\n<tr><td>1</td><td>2</td></tr>\n</tbody></table>");
});

test("parseArgs: --state joins multi-word names; next flag stops the join", () => {
  assert.equal(parseArgs(["update", "ARSENAL-7", "--state", "In", "Progress"]).opts.state, "In Progress");
  assert.equal(parseArgs(["--state", "In", "--priority", "high"]).opts.state, "In");
  assert.equal(parseArgs(["--state", "Done"]).opts.state, "Done");
});

test("parseArgs: --parent \"\" keeps the empty-string value (clear semantics depend on it); bare --state is true", () => {
  assert.equal(parseArgs(["update", "X", "--parent", ""]).opts.parent, "");
  assert.equal(parseArgs(["--state"]).opts.state, true);
});

test("cmdPlan --full: multiple active roots walk each (a stale root cannot hide the tree)", async () => {
  const realFetch = globalThis.fetch;
  const json = (body) => Promise.resolve({ ok: true, status: 200, text: async () => JSON.stringify(body) });
  globalThis.fetch = (url) => {
    const u = String(url);
    if (u.includes("/issue-types/")) return json([{ id: "t1", name: "Plan", is_default: true }]);
    if (u.includes("/states/")) return json({ results: [
      { id: "s-done", name: "Done", group: "completed" },
      { id: "s-active", name: "In Progress", group: "started" },
    ] });
    if (u.includes("/labels/")) return json({ results: [] });
    if (u.includes("/sub-issues/")) {
      const id = u.match(/issues\/([^/]+)\/sub-issues/)[1];
      return json({ sub_issues: id === "r1" ? [
        { id: "c1", sequence_id: 2, state_group: "completed", name: "child", sub_issues_count: 0 },
      ] : [] });
    }
    if (u.includes("issues/?filters=")) return json({ results: [
      { id: "r1", name: "live plan", parent_id: null, state_id: "s-active" },
      { id: "r2", name: "done plan (excluded)", parent_id: null, state_id: "s-done" },
      { id: "r3", name: "second active", parent_id: null, state_id: "s-active" },
    ] });
    throw new Error("unexpected url: " + u);
  };
  const logs = [], errs = [];
  const ol = console.log, oe = console.error;
  console.log = (...a) => logs.push(a.join(" "));
  console.error = (...a) => errs.push(a.join(" "));
  try {
    await cmdPlan(true);
  } finally {
    console.log = ol; console.error = oe; globalThis.fetch = realFetch;
  }
  assert.match(errs.join("\n"), /2 active plan roots — walking each/);
  assert.equal(logs.filter((l) => l.startsWith("ROOT\t")).length, 2);
  assert.ok(logs.some((l) => l.includes("\tchild\t")), "tree walked under the first root");
});

test("validateInvocation: happy paths pass", () => {
  assert.equal(validateInvocation("get", {}, ["get", "ARSENAL-7"]), true);
  assert.equal(validateInvocation("update", { state: "Done" }, ["update", "ARSENAL-7"]), true);
  assert.equal(validateInvocation("comment", { commentFile: "x.md" }, ["comment", "ARSENAL-7"]), true);
  assert.equal(validateInvocation("comment", {}, ["comment", "ARSENAL-7", "text", "words"]), true); // text positionals legal
  assert.equal(validateInvocation("search", {}, ["search", "some", "query"]), true);
  assert.equal(validateInvocation("plan", { full: true }, ["plan"]), true);
  assert.equal(validateInvocation("delete", { yes: true }, ["delete", "ARSENAL-7"]), true);
  assert.equal(validateInvocation("bogus", {}, ["bogus"]), true); // unknown command → usage banner branch
});

test("validateInvocation rejects with pinned messages, exit 2", () => {
  const cases = [
    ["update", { help: true }, ["update"], /unknown flag --help for update - valid flags: .*/],
    ["update", { ["bogusFlag=X"]: true }, ["update", "ARSENAL-7"], /unknown flag --bogus-flag=\.\.\. for update/],
    ["update", { parent: true }, ["update", "ARSENAL-7"], /--parent requires a value - use the space form: --parent <value>/],
    ["update", { ["state=Done"]: true }, ["update", "ARSENAL-7"], /--state=\.\.\. is not supported - use the space form: --state <value>/],
    ["get", {}, ["get"], /get requires an id argument \(full identifier or uuid\)/],
    ["get", {}, ["get", "ARSENAL-7", "extra"], /get takes exactly one id argument/],
    ["list", {}, ["list", "junk"], /list takes no positional arguments/],
    ["search", {}, ["search"], /search requires a query/],
    ["search", {}, ["search", "   "], /search requires a query/],
    ["create", {}, ["create"], /create requires --name/],
    ["create", { name: "T", parent: true }, ["create"], /--parent requires a value - use the space form: --parent <value>/],
    ["create", { name: "T" }, ["create", "junk"], /create takes no positional arguments/],
    ["comment", {}, ["comment"], /comment requires an id argument \(full identifier or uuid\)/],
  ];
  for (const [cmd, opts, rest, re] of cases) {
    const c = capture(() => validateInvocation(cmd, opts, rest));
    assert.equal(c.result, false, String(re));
    assert.equal(c.exitCode, 2, String(re));
    assert.match(c.errs.join("\n"), re, String(re));
    c.restore();
  }
});

test("validateInvocation: zero-flag commands, bare handoff write-flag, comments/subs/delete id rules", () => {
  const c1 = capture(() => validateInvocation("get", { full: true }, ["get"]));
  assert.equal(c1.result, false);
  assert.match(c1.errs.join("\n"), /unknown flag --full for get/);
  c1.restore();
  const c2 = capture(() => validateInvocation("handoff", { writeMd: true }, ["handoff"]));
  assert.equal(c2.result, false);
  assert.match(c2.errs.join("\n"), /--write-md requires a value/);
  c2.restore();
  const c3 = capture(() => validateInvocation("comments", {}, ["comments"]));
  assert.equal(c3.result, false);
  assert.match(c3.errs.join("\n"), /comments requires an id argument/);
  c3.restore();
  assert.equal(validateInvocation("comments", {}, ["comments", "ARSENAL-7"]), true);
  const c4 = capture(() => validateInvocation("delete", { yes: true }, ["delete"]));
  assert.equal(c4.result, false);
  assert.match(c4.errs.join("\n"), /delete requires an id argument/);
  c4.restore();
  assert.equal(validateInvocation("subs", {}, ["subs", "ARSENAL-7"]), true);
});

test("spawn comment: no text and no --comment-file -> pinned usage error, exit 2, no token read", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("comment", "ARSENAL-7");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /comment requires text or --comment-file <path>/);
});

test("spawn update: unknown flag --help -> usage error, exit 2 (never a 404 lookup)", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("update", "ARSENAL-7", "--help");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /unknown flag --help for update/);
});

test("spawn get: missing id -> usage error, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("get");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /get requires an id argument/);
});

test("spawn search: missing query -> usage error, exit 2", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("search");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /search requires a query/);
});

test("spawn update: bare --desc-md -> value-required usage error, exit 2 (never an empty description)", { skip: SPAWN_BLOCKED }, async () => {
  const r = await run("update", "ARSENAL-7", "--desc-md");
  assert.equal(r.code, 2);
  assert.match(r.stderr, /--desc-md requires a value/);
});
