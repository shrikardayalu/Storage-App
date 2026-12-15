/**
 * Guides written for one language market (content/locales/guides/<language>/<slug>.md).
 *
 * Each one is a local edition of the English guide with the same slug: same facts,
 * written for how people in that market search. The pair is linked with hreflang
 * both ways, and the page lives at /<language>/guides/<slug>.
 *
 * Frontmatter: title, description, quickAnswer, published, updated. Internal links
 * must point at a page that exists (this language's home or guides, or an English
 * guide), or the build fails.
 */
import fs from "node:fs";
import path from "node:path";
import matter from "gray-matter";
import { getAllGuides, markdownToHtml, renderArticle } from "@/lib/guides";
import { localizedPath, translations, type Translation } from "@/lib/locales";

export type MarketGuideMeta = {
  language: Translation;
  slug: string;
  title: string;
  description: string;
  quickAnswer: string;
  published: string;
  updated: string;
};

const ROOT = path.join(process.cwd(), "content", "locales", "guides");

function date(value: unknown, field: string, file: string) {
  if (value instanceof Date) return value.toISOString().slice(0, 10);
  if (typeof value === "string" && /^\d{4}-\d{2}-\d{2}$/.test(value)) return value;
  throw new Error(`${file}: "${field}" must be a YYYY-MM-DD date`);
}

function text(data: Record<string, unknown>, field: string, file: string) {
  const value = data[field];
  if (typeof value !== "string" || !value.trim()) throw new Error(`${file}: "${field}" is missing`);
  return value.trim();
}

let cache: { meta: MarketGuideMeta; body: string }[] | null = null;

function load() {
  if (cache) return cache;
  const english = new Set(getAllGuides().map((g) => g.slug));
  const all: { meta: MarketGuideMeta; body: string }[] = [];
  for (const language of translations) {
    const dir = path.join(ROOT, language);
    if (!fs.existsSync(dir)) continue;
    for (const name of fs.readdirSync(dir).filter((n) => n.endsWith(".md")).sort()) {
      const file = `content/locales/guides/${language}/${name}`;
      const slug = name.replace(/\.md$/, "");
      if (!english.has(slug)) throw new Error(`${file}: no English guide "${slug}" to pair it with`);
      const { data, content } = matter(fs.readFileSync(path.join(dir, name), "utf8"));
      all.push({
        meta: {
          language, slug,
          title: text(data, "title", file),
          description: text(data, "description", file),
          quickAnswer: text(data, "quickAnswer", file),
          published: date(data.published, "published", file),
          updated: date(data.updated, "updated", file),
        },
        body: content,
      });
    }
  }
  const pages = new Set(all.map((g) => marketGuidePath(g.meta.language, g.meta.slug)));
  for (const { meta, body } of all) {
    for (const [, href] of body.matchAll(/\]\((\/[^)\s#]*)/g)) {
      const ok = pages.has(href) || href === localizedPath(meta.language, "/")
        || (href.startsWith("/guides/") && english.has(href.slice(8)));
      if (!ok) throw new Error(`${meta.language}/${meta.slug}.md links to ${href}, which doesn't exist`);
    }
  }
  cache = all;
  return all;
}

export function marketGuidePath(language: Translation, slug: string) {
  return `${localizedPath(language, "/")}/guides/${slug}`;
}

export function getMarketGuides(language?: Translation): MarketGuideMeta[] {
  return load().filter((g) => !language || g.meta.language === language).map((g) => g.meta);
}

export function getMarketGuide(language: Translation, slug: string) {
  const found = load().find((g) => g.meta.language === language && g.meta.slug === slug);
  if (!found) return null;
  return { ...found.meta, ...renderArticle(found.body), quickAnswerHtml: markdownToHtml(found.meta.quickAnswer) };
}

/** hreflang links for an English guide and its local editions, or undefined if it has none. */
export function marketAlternates(slug: string) {
  const editions = load().filter((g) => g.meta.slug === slug);
  if (!editions.length) return undefined;
  return {
    en: `/guides/${slug}`,
    ...Object.fromEntries(editions.map((g) => [g.meta.language, marketGuidePath(g.meta.language, slug)])),
    "x-default": `/guides/${slug}`,
  };
}
