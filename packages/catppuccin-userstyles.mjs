// Catppuccin's userstyles compiled in another palette, as Stylus style objects (sections, no
// source), for `theme` to write into Stylus's storage. Every flavour is the given palette.
//   catppuccin-userstyles < {"flavor": "mocha"|"latte", "colors": {"base": "#rrggbb", …}}
// prints [{name, homepage, hosts, sections}]; a style that fails to compile is left out.
import { readFileSync, readdirSync, existsSync } from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";

const less = createRequire(import.meta.url)(process.env.LESS_MODULE);
const SRC = process.env.USERSTYLES;
const LIB = "https://userstyles.catppuccin.com/lib/";
const NAMES = ["rosewater", "flamingo", "pink", "mauve", "red", "maroon", "peach", "yellow",
  "green", "teal", "sky", "sapphire", "blue", "lavender", "text", "subtext1", "subtext0",
  "overlay2", "overlay1", "overlay0", "surface2", "surface1", "surface0", "base", "mantle", "crust"];
const FROM_CSS = { url: "urls", "url-prefix": "urlPrefixes", domain: "domains", regexp: "regexps" };

// --- CSS filters that turn black into a colour (the icons' -filter variables) ---

const clamp = x => Math.min(1, Math.max(0, x));
const mul = (m, c) => [0, 1, 2].map(i => clamp(m[i * 3] * c[0] + m[i * 3 + 1] * c[1] + m[i * 3 + 2] * c[2]));

function apply([inv, sep, sat, hue, bri, con]) {
  let c = [inv, inv, inv]; // invert() of black
  const s = sep;
  c = mul([0.393 + 0.607 * (1 - s), 0.769 - 0.769 * (1 - s), 0.189 - 0.189 * (1 - s),
    0.349 - 0.349 * (1 - s), 0.686 + 0.314 * (1 - s), 0.168 - 0.168 * (1 - s),
    0.272 - 0.272 * (1 - s), 0.534 - 0.534 * (1 - s), 0.131 + 0.869 * (1 - s)], c);
  c = mul([0.213 + 0.787 * sat, 0.715 - 0.715 * sat, 0.072 - 0.072 * sat,
    0.213 - 0.213 * sat, 0.715 + 0.285 * sat, 0.072 - 0.072 * sat,
    0.213 - 0.213 * sat, 0.715 - 0.715 * sat, 0.072 + 0.928 * sat], c);
  const a = hue * Math.PI / 180, cos = Math.cos(a), sin = Math.sin(a);
  c = mul([0.213 + cos * 0.787 - sin * 0.213, 0.715 - cos * 0.715 - sin * 0.715, 0.072 - cos * 0.072 + sin * 0.928,
    0.213 - cos * 0.213 + sin * 0.143, 0.715 + cos * 0.285 + sin * 0.140, 0.072 - cos * 0.072 - sin * 0.283,
    0.213 - cos * 0.213 - sin * 0.787, 0.715 - cos * 0.715 + sin * 0.715, 0.072 + cos * 0.928 + sin * 0.072], c);
  c = c.map(x => clamp(x * bri));
  return c.map(x => clamp((x - 0.5) * con + 0.5));
}

const LIMITS = [[0, 1], [0, 1], [0, 75], [0, 360], [0, 2], [0, 2]];

function filter(hex) {
  const want = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255);
  const loss = p => apply(p).reduce((s, x, i) => s + (x - want[i]) ** 2, 0);
  // a fixed seed per colour: the same palette gives the same filters every run
  let seed = parseInt(hex.slice(1), 16) || 1;
  const rand = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
  let best = null, bestLoss = Infinity;
  for (let start = 0; start < 100 && bestLoss > 1e-6; start++) {
    let p = LIMITS.map(([lo, hi]) => lo + rand() * (hi - lo)), l = loss(p);
    let step = LIMITS.map(([lo, hi]) => (hi - lo) / 4);
    while (step.some((s, i) => s > (LIMITS[i][1] - LIMITS[i][0]) * 1e-4)) {
      let moved = false;
      for (let i = 0; i < p.length; i++) {
        for (const d of [step[i], -step[i]]) {
          const q = p.slice();
          q[i] = Math.min(LIMITS[i][1], Math.max(LIMITS[i][0], q[i] + d));
          const lq = loss(q);
          if (lq < l) { p = q; l = lq; moved = true; }
        }
      }
      if (!moved) step = step.map(s => s / 2);
    }
    if (l < bestLoss) { best = p; bestLoss = l; }
  }
  const [inv, sep, sat, hue, bri, con] = best;
  const pct = x => `${Math.round(x * 1000) / 10}%`;
  return `brightness(0) saturate(100%) invert(${pct(inv)}) sepia(${pct(sep)}) saturate(${pct(sat)})` +
    ` hue-rotate(${Math.round(hue * 10) / 10}deg) brightness(${pct(bri)}) contrast(${pct(con)})`;
}

// --- usercss ---

function meta(source) {
  const block = source.match(/==UserStyle==([\s\S]*?)==\/UserStyle==/)?.[1] ?? "";
  const get = key => block.match(new RegExp(`^@${key}\\s+(.+)$`, "m"))?.[1].trim();
  const vars = {};
  for (const [, type, name, rest] of block.matchAll(/^@var\s+(\w+)\s+([\w-]+)\s+"[^"]*"\s+(.+)$/gm)) {
    let value;
    if (type === "select") {
      const options = JSON.parse(rest).map(o => o.split(":")[0]);
      value = (JSON.parse(rest).find(o => o.endsWith("*")) ?? JSON.parse(rest)[0]).split(":")[0];
      if (!options.includes(value)) value = options[0];
    } else if (type === "checkbox") {
      value = rest.trim();
    } else if (type === "range" || type === "number") {
      const [def, , , , unit = ""] = JSON.parse(rest.replace(/'/g, '"'));
      value = `${def}${unit}`;
    } else {
      value = rest.trim().replace(/^"(.*)"$/, "$1");
    }
    vars[`@${name}`] = value;
  }
  return { name: get("name"), homepage: get("homepageURL"), vars };
}

// top-level @-moz-document blocks of compiled CSS -> Stylus sections; @imports less hoisted
// to the top are kept, in a section that matches wherever the style does
function sections(css) {
  const out = [];
  const imports = [];
  let i = 0;
  const skip = () => {
    // past a comment or a string at i, if there is one
    if (css.startsWith("/*", i)) { i = css.indexOf("*/", i + 2) + 2 || css.length; return true; }
    if (css[i] === '"' || css[i] === "'") {
      const q = css[i++];
      while (i < css.length && css[i] !== q) i += css[i] === "\\" ? 2 : 1;
      i++;
      return true;
    }
    return false;
  };
  while (i < css.length) {
    if (skip()) continue;
    if (css.startsWith("@import", i)) {
      const end = css.indexOf(";", i);
      imports.push(css.slice(i, end + 1));
      i = end + 1;
      continue;
    }
    if (!css.startsWith("@-moz-document", i)) { i++; continue; }
    const start = i + "@-moz-document".length;
    // the block's brace, not one in a quoted regexp like "[a-z]{2}"
    i = start;
    while (i < css.length && css[i] !== "{") if (!skip()) i++;
    const open = i;
    const prelude = css.slice(start, open);
    let depth = 1;
    i = open + 1;
    while (i < css.length && depth) {
      if (skip()) continue;
      if (css[i] === "{") depth++;
      else if (css[i] === "}") depth--;
      i++;
    }
    const sec = { code: css.slice(open + 1, i - 1).trim() };
    const rx = /(url-prefix|url|domain|regexp)\(\s*(?:"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)'|([^)]*?))\s*\)/gi;
    for (const [, fn, dq, sq, bare] of prelude.matchAll(rx)) {
      const quoted = dq ?? sq;
      // as Stylus's own LESS path: a quoted value has its doubled backslashes undone
      (sec[FROM_CSS[fn.toLowerCase()]] ??= []).push(quoted != null ? quoted.replace(/\\\\/g, "\\") : bare);
    }
    if (sec.code) out.push(sec);
  }
  if (imports.length && out.length) {
    const all = { code: imports.join("\n") };
    for (const key of Object.values(FROM_CSS)) {
      const v = [...new Set(out.flatMap(s => s[key] ?? []))];
      if (v.length) all[key] = v;
    }
    out.unshift(all);
  }
  return out;
}

// the sites a style covers, as host names, so the generic style can stay off them
function hosts(secs) {
  const out = new Set();
  for (const s of secs) {
    for (const d of s.domains ?? []) out.add(d.toLowerCase());
    for (const u of [...(s.urls ?? []), ...(s.urlPrefixes ?? [])]) {
      try { out.add(new URL(u).hostname.toLowerCase()); } catch { /* not a url */ }
    }
    for (const r of s.regexps ?? []) {
      const m = r.replace(/\\\//g, "/").match(/^\^?https?\??:\/\/(?:\(\?:[^)]*\)\??)?((?:[a-z0-9-]+\\\.)+[a-z]{2,})/i);
      if (m) out.add(m[1].replace(/\\\./g, ".").toLowerCase());
    }
  }
  return [...out].sort();
}

const input = JSON.parse(readFileSync(0, "utf8"));
const { flavor, colors } = input;
const flat = NAMES.map(n => `@${n}: ${colors[n]};`).join(" ");
const filters = NAMES.map(n => `@${n}: ${filter(colors[n])};`).join(" ");
const flavors = body => `{ ${["latte", "frappe", "macchiato", "mocha"].map(f => `@${f}: { ${body} };`).join(" ")} }`;
const palette = { "@catppuccin": flavors(flat), "@catppuccin-filters": flavors(filters) };

const out = [];
for (const dir of readdirSync(path.join(SRC, "styles")).sort()) {
  const file = path.join(SRC, "styles", dir, "catppuccin.user.less");
  if (!existsSync(file)) continue;
  const source = readFileSync(file, "utf8").replaceAll(LIB, path.join(SRC, "lib") + "/");
  const m = meta(source);
  const vars = { ...m.vars, "@lightFlavor": flavor, "@darkFlavor": flavor, "@accentColor": "mauve" };
  try {
    const { css } = await less.render(source, {
      filename: file,
      math: "parens-division",
      modifyVars: { ...vars, ...palette },
    });
    const secs = sections(css);
    if (secs.length) out.push({ name: m.name ?? dir, homepage: m.homepage, hosts: hosts(secs), sections: secs });
  } catch (e) {
    process.stderr.write(`catppuccin-userstyles: ${dir}: ${e.message}\n`);
  }
}
process.stdout.write(JSON.stringify(out));
