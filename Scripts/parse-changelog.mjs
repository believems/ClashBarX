#!/usr/bin/env node
/**
 * CHANGELOG.md 格式验证器（发版链「双解析器验证」的文档站侧解析器平移版）。
 *
 * 原为 docs/ 文档站的 changelog 构建脚本（docs/scripts/parse-changelog.mjs），
 * 文档站删除后平移至 Scripts/ 并改为纯验证器：解析逻辑与原版逐字一致，
 * 只把 IO 壳从「写 docs/src/data/changelog.generated.json」改为
 * stdout 报告＋exit code（解析失败 / 零版本条目 → 非零退出）。
 */
import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const sourcePath = path.join(repoRoot, 'CHANGELOG.md');

/**
 * Stable timestamp derived from the source file so repeated runs over an
 * unchanged CHANGELOG.md produce identical reports.
 * @returns {Promise<string>}
 */
async function sourceTimestamp() {
  try {
    const info = await stat(sourcePath);
    return info.mtime.toISOString();
  } catch {
    return new Date(0).toISOString();
  }
}

/** @typedef {'feature' | 'improve' | 'fix'} CategoryKey */

const CATEGORY_HEADINGS = [
  {
    key: /** @type {CategoryKey} */ ('feature'),
    re: /^\*\*[^*]*新增功能/,
  },
  {
    key: /** @type {CategoryKey} */ ('improve'),
    re: /^\*\*[^*]*优化改进/,
  },
  {
    key: /** @type {CategoryKey} */ ('fix'),
    re: /^\*\*[^*]*修复问题/,
  },
];

// win- 前缀是 Windows 首发版的 tag（win-v1.0.0），同样按版本节解析，避免其条目并入上一节。
const VERSION_RE = /^##\s+(win-v?\d+\.\d+\.\d+|v?\d+\.\d+\.\d+)\s*$/;
const BADGE_RE = /!\[[^\]]*\]\(https?:\/\/[^)]+\)\s*/g;
const EMPTY_ITEM_RE = /暂无内容/;

/**
 * @param {string} markdown
 * @param {string} generatedAt
 * @returns {{ ok: boolean, releases: Array<{ version: string, summary: string, categories: Record<CategoryKey, Array<{ text: string }>> }>, generatedAt: string, source: string }}
 */
function parseChangelog(markdown, generatedAt) {
  const lines = markdown.replace(/\r\n/g, '\n').split('\n');
  /** @type {Array<{ version: string, summary: string, categories: Record<CategoryKey, Array<{ text: string }>> }>} */
  const releases = [];

  /** @type {{ version: string, summary: string, categories: Record<CategoryKey, Array<{ text: string }>> } | null} */
  let current = null;
  /** @type {CategoryKey | null} */
  let category = null;
  /** @type {string[]} */
  let summaryLines = [];
  let inSummary = false;

  const flushSummary = () => {
    if (!current) return;
    // Only apply when we actually collected quote lines; never clobber an
    // already-written summary with an empty re-flush (e.g. on ### headings).
    if (summaryLines.length === 0) {
      inSummary = false;
      return;
    }
    const text = summaryLines
      .map((line) => line.replace(/^>\s?/, '').trim())
      .filter(Boolean)
      .join(' ')
      .trim();
    if (text) current.summary = text;
    summaryLines = [];
    inSummary = false;
  };

  const startRelease = (version) => {
    flushSummary();
    current = {
      version: version.startsWith('v') || version.startsWith('win-v') ? version : `v${version}`,
      summary: '',
      categories: {
        feature: [],
        improve: [],
        fix: [],
      },
    };
    category = null;
    releases.push(current);
  };

  for (const rawLine of lines) {
    const line = rawLine.trimEnd();
    const trimmed = line.trim();

    const versionMatch = trimmed.match(VERSION_RE);
    if (versionMatch) {
      startRelease(versionMatch[1]);
      continue;
    }

    if (!current) continue;

    // Horizontal rule / section chrome — ignore
    if (trimmed === '---' || trimmed.startsWith('###')) {
      flushSummary();
      category = null;
      continue;
    }

    // Badges row under version heading
    if (/^!\[/.test(trimmed) && /shields\.io|img\.shields\.io/.test(trimmed)) {
      continue;
    }

    // Blockquote summary
    if (trimmed.startsWith('>')) {
      // summary only before categories start
      if (!category && current.categories.feature.length === 0) {
        inSummary = true;
        summaryLines.push(trimmed);
      }
      continue;
    }

    if (inSummary && trimmed === '') {
      flushSummary();
      continue;
    }

    if (inSummary && trimmed !== '') {
      // non-quote content ends summary
      flushSummary();
    }

    // Category heading
    let matchedCategory = false;
    for (const heading of CATEGORY_HEADINGS) {
      if (heading.re.test(trimmed)) {
        flushSummary();
        category = heading.key;
        matchedCategory = true;
        break;
      }
    }
    if (matchedCategory) continue;

    // List item under a category
    if (category && trimmed.startsWith('-')) {
      const itemText = cleanItemText(trimmed.replace(/^-\s*/, ''));
      if (!itemText || EMPTY_ITEM_RE.test(itemText)) continue;
      current.categories[category].push({ text: itemText });
    }
  }

  flushSummary();

  // Drop releases that somehow have no content at all
  const nonEmpty = releases.filter((release) => {
    const { feature, improve, fix } = release.categories;
    return (
      release.summary.length > 0 ||
      feature.length > 0 ||
      improve.length > 0 ||
      fix.length > 0
    );
  });

  return {
    ok: true,
    releases: nonEmpty,
    generatedAt,
    source: 'CHANGELOG.md',
  };
}

/**
 * Strip shields badges and collapse whitespace; keep markdown emphasis.
 * @param {string} text
 */
function cleanItemText(text) {
  return text
    .replace(BADGE_RE, '')
    .replace(/\s+/g, ' ')
    .trim();
}

/**
 * @param {unknown} error
 */
function errorMessage(error) {
  if (error instanceof Error) return error.message;
  return String(error);
}

async function main() {
  const generatedAt = await sourceTimestamp();

  try {
    const markdown = await readFile(sourcePath, 'utf8');
    const data = parseChangelog(markdown, generatedAt);

    if (data.releases.length === 0) {
      console.warn(`[parse-changelog] FAIL: no releases parsed from ${sourcePath}`);
      process.exitCode = 1;
      return;
    }

    for (const release of data.releases) {
      const { feature, improve, fix } = release.categories;
      console.log(
        `[parse-changelog] ${release.version}: feature ${feature.length}, improve ${improve.length}, fix ${fix.length}`,
      );
    }
    console.log(`[parse-changelog] OK: ${data.releases.length} releases from ${path.relative(repoRoot, sourcePath)}`);
  } catch (error) {
    console.warn(`[parse-changelog] FAIL: ${errorMessage(error)}`);
    process.exitCode = 1;
  }
}

await main();
