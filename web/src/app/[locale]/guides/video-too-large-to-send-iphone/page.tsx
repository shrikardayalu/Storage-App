import { AppCta } from "@/components/app-cta";
import { LocalizedHeader } from "@/components/localized-header";
import { getTranslation, localizedMetadata } from "@/lib/localized-content";
import { guidePath } from "@/lib/locales";

type Props = PageProps<"/[locale]/guides/video-too-large-to-send-iphone">;
export const instant = false;

export async function generateMetadata({ params }: Props) {
  return localizedMetadata((await params).locale, guidePath);
}

export default async function LocalizedGuide({ params }: Props) {
  const { language, copy } = getTranslation((await params).locale);
  return (
    <>
      <LocalizedHeader language={language} path={guidePath} label={copy.language} />
      <main id="main" className="mx-auto w-full max-w-3xl flex-1 px-5 py-14 sm:py-20">
        <article>
          <h1 className="font-display text-4xl leading-tight font-extrabold text-balance sm:text-5xl">{copy.guideTitle}</h1>
          <p className="mt-5 text-xl leading-relaxed text-ink-soft">{copy.guideDescription}</p>
          {[
            ["AirDrop", copy.airDrop], ["Mail Drop", copy.mailDrop],
            [copy.trimTitle, copy.trim], [copy.copyTitle, copy.copy],
          ].map(([title, body]) => (
            <section key={title} className="mt-9">
              <h2 className="font-display text-2xl font-bold">{title}</h2>
              <p className="mt-2 text-lg leading-relaxed">{body}</p>
            </section>
          ))}
        </article>
        <aside className="sticker mt-12 p-6">
          <p className="mb-5 text-lg">{copy.description}</p>
          <AppCta campaign={`video-guide-${language}`} label={copy.download} note={copy.note} />
        </aside>
      </main>
    </>
  );
}
