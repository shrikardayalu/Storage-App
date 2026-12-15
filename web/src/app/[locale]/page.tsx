import { AppCta } from "@/components/app-cta";
import { Illustration } from "@/components/ink";
import { LocalizedHeader } from "@/components/localized-header";
import { getTranslation, localizedMetadata } from "@/lib/localized-content";
import { guidePath, localizedPath } from "@/lib/locales";
import { getMarketGuides, marketGuidePath } from "@/lib/market-guides";

export const instant = false;

export async function generateMetadata({ params }: PageProps<"/[locale]">) {
  return localizedMetadata((await params).locale, "/");
}

export default async function LocalizedHome({ params }: PageProps<"/[locale]">) {
  const { language, copy } = getTranslation((await params).locale);
  return (
    <>
      <LocalizedHeader language={language} path="/" label={copy.language} />
      <main id="main" className="mx-auto w-full max-w-5xl flex-1 px-5 pb-20">
        <section className="grid items-center gap-8 py-14 sm:grid-cols-[3fr_1fr] sm:py-24">
          <div>
            <h1 className="font-display text-4xl leading-tight font-extrabold text-balance sm:text-6xl">{copy.title}</h1>
            <p className="mt-5 max-w-2xl text-xl leading-relaxed text-ink-soft">{copy.description}</p>
            <div className="mt-7">
              <AppCta campaign={`home-${language}`} label={copy.download} note={copy.note} />
            </div>
          </div>
          <Illustration name="ill-compress" size={200} priority className="mx-auto hidden -rotate-6 sm:block" />
        </section>
        <div className="grid gap-5 sm:grid-cols-3">
          {([
            ["ill-video", copy.videoTitle, copy.video],
            ["ill-photo", copy.photoTitle, copy.photo],
            ["ill-lock", copy.privacyTitle, copy.privacy],
          ] as const).map(([art, title, body]) => (
            <section key={art} className="sticker p-6">
              <Illustration name={art} size={56} />
              <h2 className="mt-5 font-display text-2xl font-bold">{title}</h2>
              <p className="mt-3 leading-relaxed text-ink-soft">{body}</p>
            </section>
          ))}
        </div>
        <section className="mt-14 rounded-3xl bg-mint-soft p-7 sm:p-10">
          <h2 className="font-display text-2xl font-bold">
            <a href={localizedPath(language, guidePath)} className="underline underline-offset-4">{copy.guideTitle}</a>
          </h2>
          <p className="mt-3 max-w-2xl leading-relaxed">{copy.guideDescription}</p>
        </section>
        {getMarketGuides(language).map((guide) => (
          <section key={guide.slug} className="mt-5 rounded-3xl bg-mint-soft p-7 sm:p-10">
            <h2 className="font-display text-2xl font-bold">
              <a href={marketGuidePath(language, guide.slug)} className="underline underline-offset-4">{guide.title}</a>
            </h2>
            <p className="mt-3 max-w-2xl leading-relaxed">{guide.description}</p>
          </section>
        ))}
      </main>
    </>
  );
}
