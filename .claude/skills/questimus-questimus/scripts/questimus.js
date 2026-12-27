#!/usr/bin/env node
// Questimus CLI — Questimus project skill.
// Reads the agent token from `.token` next to this script (gitignored, deployed
// by Arsenal/scripts/deploy-tokens.ps1). Project id is baked in (per-skill copy).
//
// Usage: node questimus.js <command> [args]
//   states | labels | types          — id/name maps (cached per run)
//   handoff [--write-md "..."]       — print the HANDOFF page content; with a
//     [--write-html "..."]             write flag, create-or-update the page
//     [--write-file <path>]            (markdown file → HTML) and exit;
//     [--page-name <name>]             target page (default HANDOFF)
//   get <id-or-identifier>           — work-item detail (uuid or QUESTIMUS-7)
//   list [--state N] [--type N] [--label N] [--priority P] [--assignee UUID]
//   subs <id>                        — sub-issues of a work item
//   plan [--full]                    — active plan root (Plan, no parent, not Done) + tree
//   create --name "..." [--desc-md "..."|--desc-html "..."|--desc-file <path>] [--state N] [--priority P]
//          [--type N] [--label N] [--parent ID] [--assignee karol|UUID] [--ext-source S] [--ext-id I]
//          [--start-date YYYY-MM-DD] [--due-date YYYY-MM-DD]
//   update <id> [--state N] [--priority P] [--label N] [--label-add N] [--type N] [--name "..."]
//          [--desc-md "..."|--desc-html "..."|--desc-file <path>] [--parent ID | ""]
//          [--start-date YYYY-MM-DD | ""] [--due-date YYYY-MM-DD | ""]   ("" clears the date)
//   comment <id> "text"              — markdown text → comment (or --comment-file <path>)
//   comments <id>                    — read a work item's comment thread
//   search <query>                  — search name/sequence/identifier
//   delete <id> --yes                — PERMANENT delete (requires --yes)
//
// Unknown flags, missing ids, and missing required values are usage errors
// (exit 2) — never silent lookups or 404s. --state accepts multi-word names
// unquoted ("--state In Progress" is joined).
//
// Exit codes: 0 ok, 1 error, 2 usage. 429 retried 3x with backoff.

import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BASE = "http://localhost:7000";
const PROJECT_ID = "ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3"; // Questimus
const WORKSPACE = "main";
const TOKEN_FILE = path.join(__dirname, "..", ".token"); // skill root (deployed by deploy-tokens.ps1)
const KAROL_ID = "a8f10b92-1ff5-4916-9ffa-6f96e40aeafb"; // Karol (workspace admin, all projects)

// token is read lazily on the first API call (validation-only runs and the
// unit tests never need it); error message/exit match the original eager read.
let token = null;
async function ensureToken() {
  if (token != null) return;
  token = (await readFile(TOKEN_FILE, "utf8")).trim();
  if (!token) {
    console.error("No token in .token — run Arsenal/scripts/deploy-tokens.ps1");
    process.exit(1);
  }
}

// ---------- tiny markdown → HTML (subset: headings, emphasis, code, links, lists, blockquote, hr, tables, paragraphs) ----------
function esc(s) {
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\u0000/g, "");
}
function inline(s) {
  // code spans are masked before bold/em so a lone `*` inside one span can never
  // pair with a lone `*` in another (ARSENAL-144: the old order produced stray
  // <em> across spans); placeholders are control chars esc/regexes ignore
  const spans = [];
  const masked = esc(s).replace(/`([^`]+)`/g, (_, code) => {
    spans.push(`<code>${code}</code>`);
    return `\u0000${spans.length - 1}\u0000`;
  })
    .replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>")
    .replace(/\*([^*]+)\*/g, "<em>$1</em>")
    .replace(/\[([^\]]+)\]\((https?:[^)\s]+)\)/g, '<a href="$2">$1</a>');
  return masked.replace(/\u0000(\d+)\u0000/g, (_, i) => spans[i]);
}
function mdToHtml(md) {
  const lines = md.replace(/\r\n/g, "\n").split("\n");
  const out = [];
  let i = 0;
  let list = null;
  const closeList = () => {
    if (list) { out.push(`</${list}>`); list = null; }
  };
  while (i < lines.length) {
    const line = lines[i];
    const h = line.match(/^(#{1,6})\s+(.+)$/);
    if (h) { closeList(); out.push(`<h${h[1].length}>${inline(h[2])}</h${h[1].length}>`); i++; continue; }
    if (/^\s*---+\s*$/.test(line)) { closeList(); out.push("<hr/>"); i++; continue; }
    const bq = line.match(/^>\s?(.*)$/);
    if (bq) { closeList(); out.push(`<blockquote>${inline(bq[1])}</blockquote>`); i++; continue; }
    const ul = line.match(/^\s*[-*]\s+(.+)$/);
    const ol = line.match(/^\s*\d+\.\s+(.+)$/);
    if (ul || ol) {
      const tag = ul ? "ul" : "ol";
      if (list !== tag) { closeList(); list = tag; out.push(`<${tag}>`); }
      out.push(`<li>${inline((ul || ol)[1])}</li>`);
      i++; continue;
    }
    if (/^\s*\|/.test(line)) {
      closeList();
      const rows = [];
      while (i < lines.length && /^\s*\|/.test(lines[i])) {
        const cells = lines[i].split("|").slice(1, -1).map((c) => c.trim());
        if (!/^[\s:|-]+$/.test(cells.join("|"))) rows.push(cells);
        i++;
      }
      out.push("<table><tbody>");
      rows.forEach((r) => {
        out.push(`<tr>${r.map((c) => `<td>${inline(c)}</td>`).join("")}</tr>`);
      });
      out.push("</tbody></table>");
      continue;
    }
    if (line.trim() === "") { closeList(); i++; continue; }
    closeList();
    out.push(`<p>${inline(line)}</p>`);
    i++;
  }
  closeList();
  return out.join("\n");
}

// ---------- HTML → text (for reading descriptions/comments) ----------
function htmlToText(html) {
  return String(html ?? "")
    .replace(/<br\s*\/?>/gi, "\n")
    .replace(/<\/(p|div|li|h[1-6]|tr|blockquote)>/gi, "\n")
    .replace(/<li[^>]*>/gi, "- ")
    .replace(/<td[^>]*>/gi, " | ")
    .replace(/<[^>]+>/g, "")
    .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&nbsp;/g, " ")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

// ---------- API ----------
async function api(method, url, body) {
  await ensureToken();
  const headers = { "X-Api-Key": token };
  if (body !== undefined) headers["Content-Type"] = "application/json";
  let attempt = 0;
  for (;;) {
    const res = await fetch(BASE + url, {
      method,
      headers,
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
    if (res.status === 429 && attempt < 3) {
      attempt++;
      await new Promise((r) => setTimeout(r, 1000 * 2 ** attempt));
      continue;
    }
    if (res.status === 204) return null;
    const text = await res.text();
    if (!res.ok) {
      const detail = (() => { try { return JSON.parse(text).detail || text; } catch { return text; } })();
      if (res.status === 401 || res.status === 403)
        throw new Error(`AUTH ${res.status}: token invalid or lacks project membership — ${detail}`);
      if (res.status === 404) throw new Error(`NOT FOUND: ${detail}`);
      if (res.status === 409) throw new Error(`CONFLICT (already exists): ${detail}`);
      throw new Error(`HTTP ${res.status}: ${detail}`);
    }
    return text ? JSON.parse(text) : null;
  }
}

// ---------- UUID resolution (cached) ----------
let metaCache = null;
async function meta() {
  if (metaCache) return metaCache;
  const [states, labels, types] = await Promise.all([
    api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/states/`),
    api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/labels/`),
    api("GET", `/api/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/issue-types/`),
  ]);
  metaCache = {
    states: states.results ?? [],
    labels: labels.results ?? [],
    types: Array.isArray(types) ? types : [],
  };
  return metaCache;
}
async function resolveState(name) {
  const m = await meta();
  const s = m.states.find((x) => x.name.toLowerCase() === String(name).toLowerCase());
  if (!s) throw new Error(`Unknown state "${name}" — known: ${m.states.map((x) => x.name).join(", ")}`);
  return s.id;
}
async function resolveLabel(name) {
  const m = await meta();
  const l = m.labels.find((x) => x.name.toLowerCase() === String(name).toLowerCase());
  if (!l) throw new Error(`Unknown label "${name}" — known: ${m.labels.map((x) => x.name).join(", ")}`);
  return l.id;
}
async function resolveType(name) {
  const m = await meta();
  const t = m.types.find((x) => x.name.toLowerCase() === String(name).toLowerCase());
  if (!t) throw new Error(`Unknown type "${name}" — known: ${m.types.map((x) => x.name).join(", ")}`);
  return t.id;
}

// ---------- description loading (--desc-file avoids shell-quoting mangling) ----------
async function loadDesc(opts) {
  if (opts.descFile) return mdToHtml(await readFile(opts.descFile, "utf8"));
  if (opts.descHtml) return opts.descHtml;
  if (opts.descMd) return mdToHtml(opts.descMd);
  return "";
}

// ---------- id resolution (identifiers like QUESTIMUS-7 -> uuid) ----------
async function resolveId(id) {
  if (/^[A-Z]+-\d+$/.test(id)) {
    const d = await api("GET", `/api/v1/workspaces/${WORKSPACE}/work-items/${id}/`);
    return d.id;
  }
  return id;
}

// ---------- date validation (--start-date / --due-date) ----------
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
function isRealDate(s) {
  if (!DATE_RE.test(s)) return false;
  const d = new Date(s);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}
function usageError(msg) {
  console.error(msg);
  process.exitCode = 2;
}
function hasDateFlag(opts) {
  return opts.startDate !== undefined || opts.dueDate !== undefined || equalsDateFlag(opts) !== null;
}
function equalsDateFlag(opts) {
  for (const key of Object.keys(opts)) {
    const m = key.match(/^(startDate|dueDate)=/);
    if (m) return m[1].replace(/[A-Z]/g, (c) => "-" + c.toLowerCase());
  }
  return null;
}
// resolves one date option: { date } | { clear } | { failed } (exit 2 set on failure)
function resolveDateFlag(flag, value, mode) {
  if (value === true) {
    usageError(`--${flag} requires a date value - try --${flag} 2026-09-20 or --${flag} "" on update to clear`);
    return { failed: true };
  }
  if (value === "") {
    if (mode === "create") {
      usageError(`--${flag} "" cannot clear at creation - omit the flag to leave it unset`);
      return { failed: true };
    }
    return { clear: true };
  }
  if (!isRealDate(value)) {
    usageError(`--${flag} expects a date in YYYY-MM-DD format - got "${value}"`);
    return { failed: true };
  }
  return { date: value };
}
// server-400 payload errors -> first error string verbatim (ARSENAL-195 contract)
function firstServerError(message) {
  const m = message.match(/^HTTP 400:\s*([\s\S]*)$/);
  if (!m) return message;
  try {
    const obj = JSON.parse(m[1]);
    const flat = [];
    const push = (x) => {
      if (typeof x === "string") flat.push(x);
      else if (x && typeof x === "object" && typeof x.msg === "string") flat.push(x.msg);
    };
    for (const v of Object.values(obj)) {
      if (Array.isArray(v)) v.forEach(push);
      else push(v);
    }
    if (flat.length) return flat[0];
  } catch { /* keep raw */ }
  return m[1];
}
// validate all date flags up front (pure local, no API calls / file I/O) so
// usage errors exit 2 deterministically and never lose to later failures.
// Returns null (no date flags), "failed" (exit 2 already set), or { sd, dd }.
function planDateFlags(opts, mode) {
  if (!hasDateFlag(opts)) return null;
  const eq = equalsDateFlag(opts);
  if (eq) { usageError(`--${eq}=... is not supported - use the space form: --${eq} 2026-09-20`); return "failed"; }
  const sd = opts.startDate !== undefined ? resolveDateFlag("start-date", opts.startDate, mode) : null;
  if (sd?.failed) return "failed";
  const dd = opts.dueDate !== undefined ? resolveDateFlag("due-date", opts.dueDate, mode) : null;
  if (dd?.failed) return "failed";
  if (mode === "create" && sd?.date && dd?.date && sd.date > dd.date) {
    console.error(`start_date (${sd.date}) cannot be after target_date (${dd.date})`);
    process.exitCode = 2;
    return "failed";
  }
  return { sd, dd };
}

// ---------- commands ----------
async function cmdStates() {
  const m = await meta();
  m.states.forEach((s) => console.log(`${s.id}\t${s.name}\t(${s.group})`));
}
async function cmdLabels() {
  const m = await meta();
  m.labels.forEach((l) => console.log(`${l.id}\t${l.name}`));
}
async function cmdTypes() {
  const m = await meta();
  m.types.forEach((t) => console.log(`${t.id}\t${t.name}\tdefault=${t.is_default}`));
}
async function cmdGet(id) {
  const url = /^[A-Z]+-\d+$/.test(id)
    ? `/api/v1/workspaces/${WORKSPACE}/work-items/${id}/`
    : `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/`;
  const d = await api("GET", url);
  console.log(JSON.stringify({
    id: d.id, name: d.name, identifier: `QUESTIMUS-${d.sequence_id}`,
    state: d.state, priority: d.priority, type: d.type, parent: d.parent,
    labels: d.labels, assignees: d.assignees, sequence_id: d.sequence_id,
    external_source: d.external_source, external_id: d.external_id,
    start_date: d.start_date ?? "", target_date: d.target_date ?? "",
    created_at: d.created_at, updated_at: d.updated_at, completed_at: d.completed_at,
    description: htmlToText(d.description_html),
  }, null, 2));
}
async function cmdList(opts) {
  const f = {};
  if (opts.state) f.state_id__in = [await resolveState(opts.state)];
  if (opts.type) f.issue_type__in = [await resolveType(opts.type)];
  if (opts.label) f.label_id__in = [await resolveLabel(opts.label)];
  if (opts.priority) f.priority__in = [opts.priority];
  if (opts.assignee) f.assignee_id__in = [opts.assignee === "karol" ? KAROL_ID : opts.assignee];
  const qs = Object.keys(f).length
    ? `?filters=${encodeURIComponent(JSON.stringify(f))}&per_page=1000`
    : "?per_page=1000";
  const r = await api("GET", `/api/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/issues/${qs}`);
  const m = await meta();
  const stateName = (id) => m.states.find((s) => s.id === id)?.name ?? id;
  const typeName = (id) => m.types.find((t) => t.id === id)?.name ?? id;
  (r.results ?? []).forEach((x) =>
    console.log(`${x.sequence_id}\t${stateName(x.state_id)}\t${typeName(x.type_id)}\t${x.priority}\t${x.start_date ?? ""}\t${x.target_date ?? ""}\t${x.name}`)
  );
  console.error(`(${(r.results ?? []).length} shown)`);
}
async function cmdSubs(id) {
  id = await resolveId(id);
  const r = await api("GET", `/api/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/issues/${id}/sub-issues/`);
  (r.sub_issues ?? []).forEach((x) =>
    console.log(`${x.sequence_id}\t${x.state_group}\t${x.sub_issues_count}\t${x.name}`)
  );
}
async function cmdPlan(full) {
  const m = await meta();
  const planType = m.types.find((t) => t.name === "Plan").id;
  const r = await api("GET", `/api/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/issues/?filters=${encodeURIComponent(JSON.stringify({ issue_type__in: [planType] }))}&per_page=1000`);
  // state_detail.name is empty in the list payload — resolve via the meta cache
  const stateName = (id) => m.states.find((s) => s.id === id)?.name ?? id;
  // root filter excludes only Done — a Cancelled root still counts as active
  const roots = (r.results ?? []).filter((x) => !x.parent_id && stateName(x.state_id) !== "Done");
  if (!roots.length) { console.error("No active plan root found (Plan type, no parent, not Done)"); process.exitCode = 1; return; }
  const walk = async (id, depth) => {
    const s = await api("GET", `/api/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/issues/${id}/sub-issues/`);
    for (const c of s.sub_issues ?? []) {
      console.log(`${"  ".repeat(depth)}${c.sequence_id}\t${c.state_group}\t${c.name}\t(${c.id})`);
      if (c.sub_issues_count > 0) await walk(c.id, depth + 1);
    }
  };
  const printRoot = (root) => console.log(`ROOT\t${root.sequence_id}\t${root.name}\t(${root.id})`);
  if (roots.length === 1) {
    const root = roots[0];
    printRoot(root);
    if (full) await walk(root.id, 1);
    return;
  }
  // multiple active roots (e.g. a Cancelled plan left behind): with --full walk
  // every root's tree so a stale root can never hide the real one (ARSENAL-144);
  // without --full keep the flat listing
  console.error(`(${roots.length} active plan roots — ${full ? "walking each" : "no single root; flat project; use --full for trees"})`);
  for (const root of roots) {
    printRoot(root);
    if (full) await walk(root.id, 1);
  }
}
async function cmdHandoff(opts) {
  const pageName = opts.pageName || "HANDOFF";
  const listUrl = `/api/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/pages/`;
  const pages = await api("GET", listUrl);
  // the pages list returns a bare array (not { results })
  const list = Array.isArray(pages) ? pages : (pages.results ?? []);
  const page = list.find((p) => p.name === pageName);

  // write mode: create-or-update the page
  if (opts.writeFile || opts.writeMd || opts.writeHtml) {
    const html = opts.writeFile ? mdToHtml(await readFile(opts.writeFile, "utf8")) : opts.writeMd ? mdToHtml(opts.writeMd) : opts.writeHtml;
    if (page) {
      const u = await api("PATCH", `${listUrl}${page.id}/`, { description_html: html });
      // ARSENAL-132: the UI editor renders the Yjs doc at .../description/
      // (description_binary), not the html mirror — clear the stale binary so
      // the UI rebuilds it from the fresh html on next open. Best-effort: if
      // the server-side empty-binary fix is not deployed yet, warn and keep
      // the html mirror as the durable record.
      try {
        await api("PATCH", `${listUrl}${page.id}/description/`, { description_binary: "" });
      } catch (e) {
        console.error(`WARNING: binary refresh failed (${e.message}) — html mirror updated, but the UI shows the old binary until the server-side empty-binary fix is live (ARSENAL-132)`);
      }
      console.log(`handoff updated (${u.id})`);
    } else {
      const c = await api("POST", listUrl, { name: pageName, description_html: html });
      console.log(`handoff created (${c.id})`);
    }
    return;
  }

  if (!page) { console.error(`Page "${pageName}" not found`); process.exitCode = 1; return; }
  const detail = await api("GET", `${listUrl}${page.id}/`);
  console.log(htmlToText(detail.description_html));
}
async function cmdCreate(opts) {
  const dp = planDateFlags(opts, "create"); // usage errors (exit 2) fire before any API call / file I/O
  if (dp === "failed") return;
  const payload = { name: opts.name, description_html: await loadDesc(opts) };
  if (opts.state) payload.state = await resolveState(opts.state);
  if (opts.priority) payload.priority = opts.priority;
  if (opts.type) payload.type_id = await resolveType(opts.type);
  if (opts.label) payload.labels = [await resolveLabel(opts.label)];
  if (opts.parent !== undefined) {
    if (opts.parent === "") {
      usageError('--parent "" cannot clear at creation - omit the flag to leave it unset');
      return;
    }
    const parentId = await resolveId(opts.parent);
    await api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${parentId}/`);
    payload.parent = parentId;
  }
  if (opts.assignee) payload.assignees = [opts.assignee === "karol" ? KAROL_ID : opts.assignee]; // ARSENAL-144
  if (opts.extSource) payload.external_source = opts.extSource;
  if (opts.extId) payload.external_id = opts.extId;
  if (dp) {
    if (dp.sd) payload.start_date = dp.sd.date;
    if (dp.dd) payload.target_date = dp.dd.date;
  }
  try {
    const c = await api("POST", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/`, payload);
    console.log(`created ${c.id} (${c.name})`);
  } catch (err) {
    if (hasDateFlag(opts) && err instanceof Error && err.message.startsWith("HTTP 400")) {
      usageError(`API rejected: ${firstServerError(err.message)}`);
      return;
    }
    throw err;
  }
}
async function cmdUpdate(id, opts) {
  const dp = planDateFlags(opts, "update"); // usage errors (exit 2) fire before any API call / file I/O
  if (dp === "failed") return;
  id = await resolveId(id);
  const payload = {};
  if (opts.state) payload.state = await resolveState(opts.state);
  if (opts.priority) payload.priority = opts.priority;
  if (opts.type) payload.type_id = await resolveType(opts.type);
  if (opts.label || opts.labelAdd) {
    // --label replaces the whole label set; --label-add appends to the existing set (deduped).
    let labels = opts.label ? [await resolveLabel(opts.label)] : [];
    if (opts.labelAdd) {
      if (!labels.length) {
        const d = await api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/`);
        labels = d.labels ?? [];
      }
      if (typeof opts.labelAdd === "string") {
        const add = await resolveLabel(opts.labelAdd);
        if (!labels.includes(add)) labels.push(add);
      }
    }
    payload.labels = labels;
  }
  if (opts.name) payload.name = opts.name;
  if (opts.parent !== undefined) {
    // ARSENAL-144: re-parenting without raw API. "" clears (null); otherwise
    // resolve identifier-or-uuid, refuse self-reference, and verify the target
    // exists (clear 404 error).
    if (opts.parent === "") {
      payload.parent = null;
    } else {
      const parentId = await resolveId(opts.parent);
      if (parentId === id) { usageError("--parent cannot be the item itself"); return; }
      await api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${parentId}/`);
      payload.parent = parentId;
    }
  }
  if (opts.descFile || opts.descHtml || opts.descMd) payload.description_html = await loadDesc(opts);
  const clearFields = [];
  if (dp) {
    // resolved-state pre-check: apply sets/clears over the current dates, refuse start > due (server does not enforce on update)
    const cur = await api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/`);
    const start = dp.sd ? (dp.sd.clear ? null : dp.sd.date) : (cur.start_date ?? null);
    const due = dp.dd ? (dp.dd.clear ? null : dp.dd.date) : (cur.target_date ?? null);
    if (start && due && start > due) {
      console.error(`start_date (${start}) cannot be after target_date (${due})`);
      process.exitCode = 2;
      return;
    }
    if (dp.sd) { payload.start_date = dp.sd.clear ? null : dp.sd.date; if (dp.sd.clear) clearFields.push("start_date"); }
    if (dp.dd) { payload.target_date = dp.dd.clear ? null : dp.dd.date; if (dp.dd.clear) clearFields.push("target_date"); }
  }
  let u;
  try {
    u = await api("PATCH", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/`, payload);
  } catch (err) {
    if (hasDateFlag(opts) && err instanceof Error && err.message.startsWith("HTTP 400")) {
      const verbatim = firstServerError(err.message);
      const dateKeys = Object.keys(payload).filter((k) => k === "start_date" || k === "target_date");
      const clearOnly = clearFields.length === 1 && dateKeys.length === 1 && dateKeys[0] === clearFields[0];
      if (clearOnly) usageError(`server rejected clearing ${clearFields[0]}: ${verbatim}`);
      else usageError(`API rejected: ${verbatim}`);
      return;
    }
    throw err;
  }
  console.log(`updated ${u.id} (${u.name})`);
  if (clearFields.length) {
    const after = await api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/`);
    const still = clearFields.filter((f) => after[f]);
    if (still.length) {
      console.error(`WARNING: ${still.join(", ")} still set after clear - server did not persist it`);
      process.exitCode = 1;
    }
  }
}
async function cmdComment(id, text, opts) {
  // ARSENAL-144 guard: an empty comment must be a usage error BEFORE any API
  // call (and before the token read — resolveId/api are not reached). The
  // --comment-file content is checked too: a whitespace-only file posts nothing.
  let body = text;
  if (opts.commentFile) body = await readFile(opts.commentFile, "utf8");
  if (!(typeof body === "string" && body.trim())) {
    usageError("comment requires text or --comment-file <path>");
    return;
  }
  id = await resolveId(id);
  await api("POST", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/comments/`, {
    comment_html: mdToHtml(body),
  });
  console.log(`commented on ${id}`);
}
async function cmdComments(id) {
  // ARSENAL-144: read a comment thread (project-scoped route — the workspace-
  // level variant 404s on this server; verified live).
  id = await resolveId(id);
  const r = await api("GET", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/comments/?per_page=1000`);
  const rows = r.results ?? [];
  console.error(`(${r.total_results ?? rows.length} comments)`);
  if ((r.total_results ?? rows.length) > rows.length) {
    console.error(`WARNING: showing ${rows.length} of ${r.total_results} comments — pagination not implemented`);
  }
  const authorOf = (c) =>
    c.user?.display_name ?? c.user?.username ?? c.user_detail?.display_name ?? c.user_detail?.username ?? "";
  for (const c of rows) console.log(`${c.created_at ?? ""}\t${authorOf(c)}\t${htmlToText(c.comment_html)}`);
}
async function cmdSearch(q) {
  const r = await api("GET", `/api/v1/workspaces/${WORKSPACE}/work-items/search/?search=${encodeURIComponent(q)}`);
  (r.issues ?? []).forEach((x) => console.log(`${x.id}\t${x.name}`));
}
async function cmdDelete(id, yes) {
  if (!yes) { console.error("delete is PERMANENT — pass --yes to confirm"); process.exit(2); }
  id = await resolveId(id);
  await api("DELETE", `/api/v1/workspaces/${WORKSPACE}/projects/${PROJECT_ID}/work-items/${id}/`);
  console.log(`deleted ${id}`);
}

// ---------- invocation validation (ARSENAL-144: unknown flags / missing ids /
// missing values are usage errors (exit 2) before any API call — never silent
// lookups that 404, and never bare value-flags posting empty content) ----------
const kebab = (k) => "--" + k.replace(/[A-Z]/g, (c) => "-" + c.toLowerCase());
const COMMAND_FLAGS = {
  states: [], labels: [], types: [],
  handoff: ["writeMd", "writeHtml", "writeFile", "pageName"],
  get: [], list: ["state", "type", "label", "priority", "assignee"],
  subs: [], plan: ["full"],
  create: ["name", "descMd", "descHtml", "descFile", "state", "priority", "type", "label", "parent", "assignee", "extSource", "extId", "startDate", "dueDate"],
  update: ["state", "priority", "label", "labelAdd", "type", "name", "descMd", "descHtml", "descFile", "parent", "startDate", "dueDate"],
  comment: ["commentFile"],
  comments: [],
  search: [],
  delete: ["yes"],
};
const BOOLEAN_FLAGS = new Set(["full", "yes"]); // flags whose bare presence is the value
const NO_POSITIONAL = new Set(["states", "labels", "types", "handoff", "plan", "list", "create"]);
// startDate/dueDate keep their own pinned ARSENAL-195 message contract
// (equals-form, bare flag, clearing) — skip them here.
const DATE_FLAGS = new Set(["startDate", "dueDate"]);
function validateInvocation(cmd, opts, rest) {
  const known = COMMAND_FLAGS[cmd];
  if (known === undefined) return true; // unknown command → usage banner in the default branch
  for (const rawKey of Object.keys(opts)) {
    const eq = rawKey.includes("=");
    const k = eq ? rawKey.split("=")[0] : rawKey;
    if (!known.includes(k)) {
      usageError(`unknown flag ${eq ? kebab(k) + "=..." : kebab(k)} for ${cmd} - valid flags: ${known.length ? known.map(kebab).join(" ") : "(none)"}`);
      return false;
    }
    if (eq && !DATE_FLAGS.has(k)) {
      usageError(`${kebab(k)}=... is not supported - use the space form: ${kebab(k)} <value>`);
      return false;
    }
    if (!eq && opts[rawKey] === true && !BOOLEAN_FLAGS.has(k) && !DATE_FLAGS.has(k)) {
      usageError(`${kebab(k)} requires a value - use the space form: ${kebab(k)} <value>`);
      return false;
    }
  }
  const extra = rest.length - 1; // positionals beyond the command name
  if (cmd === "search") {
    if (extra < 1 || !rest.slice(1).join(" ").trim()) { usageError("search requires a query"); return false; }
    return true; // rest IS the query — trailing positionals are content
  }
  if (cmd === "comment") {
    if (extra < 1) { usageError("comment requires an id argument (full identifier or uuid)"); return false; }
    return true; // rest[2..] IS the text — trailing positionals are content
  }
  if (NO_POSITIONAL.has(cmd)) {
    if (extra > 0) { usageError(`${cmd} takes no positional arguments`); return false; }
    if (cmd === "create" && !opts.name) { usageError("create requires --name"); return false; }
    return true;
  }
  // id-taking commands: get, subs, update, comments, delete
  if (extra < 1) {
    usageError(`${cmd} requires an id argument (full identifier or uuid)${typeof opts.state === "string" && opts.state.includes(" ") ? " - note: unquoted --state consumed the trailing words; put the id first" : ""}`);
    return false;
  }
  if (extra > 1) { usageError(`${cmd} takes exactly one id argument`); return false; }
  return true;
}

// ---------- arg parsing ----------
function parseArgs(argv) {
  const opts = {};
  const rest = [];
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith("--")) {
      const key = a.slice(2).replace(/-([a-z])/g, (_, c) => c.toUpperCase()); // --desc-md -> descMd
      const val = argv[i + 1] !== undefined && !argv[i + 1].startsWith("--") ? argv[++i] : true;
      // ARSENAL-144: --state is the one multi-word value — join following
      // non-flag tokens ("--state In Progress" → "In Progress")
      if (key === "state" && typeof val === "string") {
        let joined = val;
        while (argv[i + 1] !== undefined && !argv[i + 1].startsWith("--")) joined += ` ${argv[++i]}`;
        opts[key] = joined;
      } else {
        opts[key] = val;
      }
    } else rest.push(a);
  }
  return { opts, rest };
}

const isMain = process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isMain) {
  const { opts, rest } = parseArgs(process.argv.slice(2));
  const cmd = rest[0];
  if (validateInvocation(cmd, opts, rest)) {
    try {
      switch (cmd) {
        case "states": await cmdStates(); break;
        case "labels": await cmdLabels(); break;
        case "types": await cmdTypes(); break;
        case "handoff": await cmdHandoff(opts); break;
        case "get": await cmdGet(rest[1]); break;
        case "list": await cmdList(opts); break;
        case "subs": await cmdSubs(rest[1]); break;
        case "plan": await cmdPlan(opts.full); break;
        case "create": await cmdCreate(opts); break;
        case "update": await cmdUpdate(rest[1], opts); break;
        case "comment": await cmdComment(rest[1], rest.slice(2).join(" "), opts); break;
        case "comments": await cmdComments(rest[1]); break;
        case "search": await cmdSearch(rest.slice(1).join(" ")); break;
        case "delete": await cmdDelete(rest[1], opts.yes); break;
        default:
          console.error("Usage: node questimus.js <states|labels|types|handoff|get|list|subs|plan|create|update|comment|comments|search|delete> …");
          process.exit(2);
      }
    } catch (err) {
      console.error(`ERROR: ${err.message}`);
      // Don't process.exit() here: forcing teardown while the fetch client still
      // holds sockets aborts with a libuv assertion (UV_HANDLE_CLOSING) on Windows.
      // exitCode lets the loop drain and the process end cleanly.
      process.exitCode = 1;
    }
  }
}

// Pure helpers exported for the always-on contract tests (questimus.test.js):
// unit tests exercise the pinned messages and exit-2 matrix without a server or
// token; validation-only CLI runs never read .token (lazy ensureToken).
export { planDateFlags, resolveDateFlag, equalsDateFlag, hasDateFlag, firstServerError, mdToHtml, parseArgs, validateInvocation, cmdPlan };
