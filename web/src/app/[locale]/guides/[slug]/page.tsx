import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { AppCta } from "@/components/app-cta";
import { LocalizedHeader } from "@/components/localized-header";
import { getTranslation } from "@/lib/localized-content";
import { getMarketGuide, getMarketGuides, marketAlternates, marketGuidePath } from "@/lib/market-guides";
import { siteConfig } from "@/lib/site";

// A local edition of an English guide, written for one language market.
export const instant = false;

export function generateStaticParams({ params }: { params: { locale: string } }) {
  const slugs = getMarketGuides()
    .filter((g) => g.language.toLowerCase() === params.locale)
    .map((g) => ({ slug: g.slug }));
  // Cache Components wants at least one result per language. Languages with no
  // local guides yet get one placeholder, which renders the 404 page.
  return slugs.length ? slugs : [{ slug: "none" }];
}

export async function generateMetadata({ params }: PageProps<"/[locale]/guides/[slug]">): Promise<Metadata> {
  const { locale, slug } = await params;
  const { language } = getTranslation(locale);
  const guide = getMarketGuide(language, slug);
  if (!guide) return {};
  const url = marketGuidePath(language, slug);
  const region = new Intl.Locale(language).maximize();
  return {
    title: { absolute: guide.title },
    description: guide.description,
    alternates: { canonical: url, languages: marketAlternates(slug) },
    openGraph: {
      type: "article", siteName: siteConfig.name, title: guide.title, description: guide.description,
      url, locale: `${region.language}_${region.region}`, images: ["/logo.png"],
      publishedTime: guide.published, modifiedTime: guide.updated,
    },
    twitter: { card: "summary", title: guide.title, description: guide.description, images: ["/logo.png"] },
  };
}

export default async function MarketGuide({ params }: PageProps<"/[locale]/guides/[slug]">) {
  const { locale, slug } = await params;
  const { language, copy } = getTranslation(locale);
  const guide = getMarketGuide(language, slug);
  if (!guide) notFound();
  return (
    <>
      <LocalizedHeader language={language} path="/" label={copy.language} />
      <main id="main" className="mx-auto w-full max-w-3xl flex-1 px-5 py-14 sm:py-20">
        <article>
          <h1 className="font-display text-4xl leading-tight font-extrabold text-balance sm:text-5xl">{guide.title}</h1>
          <p className="mt-5 text-xl leading-relaxed text-ink-soft">{guide.description}</p>
          <div className="mt-8 rounded-2xl bg-mint-soft p-6">
            <div className="prose-guide !text-[1.1rem] !text-ink" dangerouslySetInnerHTML={{ __html: guide.quickAnswerHtml }} />
          </div>
          {guide.segments.map((html, i) => (
            <div key={i}>
              <div className="prose-guide mt-8" dangerouslySetInnerHTML={{ __html: html }} />
              {i < guide.segments.length - 1 && (
                <aside className="sticker my-10 p-6">
                  <p className="mb-5 text-lg">{copy.description}</p>
                  <AppCta campaign={`${slug}-${language}-mid`} label={copy.download} note={copy.note} />
                </aside>
              )}
            </div>
          ))}
        </article>
        <aside className="sticker mt-12 p-6">
          <p className="mb-5 text-lg">{copy.description}</p>
          <AppCta campaign={`${slug}-${language}`} label={copy.download} note={copy.note} />
        </aside>
      </main>
    </>
  );
}
