import type { MetadataRoute } from "next";
import { getAllCompareArticles } from "@/lib/compare-articles";
import { getAllGuides } from "@/lib/guides";
import { absoluteUrl } from "@/lib/site";
import { guidePath, localizedPath, translations } from "@/lib/locales";
import { getMarketGuides, marketGuidePath } from "@/lib/market-guides";

export default function sitemap(): MetadataRoute.Sitemap {
  const guides = getAllGuides();
  const newest = guides[0]?.updated;
  const comparisons = getAllCompareArticles().filter((a) => a.competitor.ready);
  const newestComparison = comparisons.map((a) => a.updated).sort().at(-1);

  return [
    { url: absoluteUrl("/"), lastModified: newest },
    ...translations.flatMap((language) => ([
      { url: absoluteUrl(localizedPath(language, "/")) },
      { url: absoluteUrl(localizedPath(language, guidePath)) },
    ])),
    ...getMarketGuides().map((g) => ({ url: absoluteUrl(marketGuidePath(g.language, g.slug)), lastModified: g.updated })),
    { url: absoluteUrl("/guides"), lastModified: newest },
    ...guides.map((guide) => ({
      url: absoluteUrl(`/guides/${guide.slug}`),
      lastModified: guide.updated,
    })),
    { url: absoluteUrl("/compare"), lastModified: newestComparison },
    ...comparisons.map((a) => ({ url: absoluteUrl(`/compare/${a.competitor.slug}`), lastModified: a.updated })),
    { url: absoluteUrl("/pricing") },
    { url: absoluteUrl("/about") },
    { url: absoluteUrl("/support") },
    { url: absoluteUrl("/privacy") },
    { url: absoluteUrl("/terms") },
  ];
}
