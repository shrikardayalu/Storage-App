import { notFound } from "next/navigation";
import type { Metadata } from "next";
import { languageAlternates, localizedPath, translations, type TranslatedPath, type Translation } from "@/lib/locales";
import { siteConfig } from "@/lib/site";
import es from "../../content/locales/es.json";
import fr from "../../content/locales/fr.json";
import de from "../../content/locales/de.json";
import it from "../../content/locales/it.json";
import ptBR from "../../content/locales/pt-BR.json";
import nl from "../../content/locales/nl.json";
import pl from "../../content/locales/pl.json";
import uk from "../../content/locales/uk.json";
import ru from "../../content/locales/ru.json";
import tr from "../../content/locales/tr.json";
import ar from "../../content/locales/ar.json";
import hi from "../../content/locales/hi.json";
import bn from "../../content/locales/bn.json";
import id from "../../content/locales/id.json";
import vi from "../../content/locales/vi.json";
import th from "../../content/locales/th.json";
import ja from "../../content/locales/ja.json";
import ko from "../../content/locales/ko.json";
import zhHans from "../../content/locales/zh-Hans.json";
import zhHant from "../../content/locales/zh-Hant.json";

const dictionaries: Record<Translation, typeof es> = {
  es,
  fr,
  de,
  it,
  "pt-BR": ptBR,
  nl,
  pl,
  uk,
  ru,
  tr,
  ar,
  hi,
  bn,
  id,
  vi,
  th,
  ja,
  ko,
  "zh-Hans": zhHans,
  "zh-Hant": zhHant,
};

export function getTranslation(segment: string) {
  const language = translations.find((code) => code.toLowerCase() === segment);
  if (!language) notFound();
  return { language, copy: dictionaries[language] };
}

export function localizedMetadata(segment: string, path: TranslatedPath): Metadata {
  const { language, copy } = getTranslation(segment);
  const canonical = localizedPath(language, path);
  const isHome = path === "/";
  const title = isHome ? `${copy.title} | ${siteConfig.name}` : copy.guideTitle;
  const description = isHome ? copy.description : copy.guideDescription;
  const locale = new Intl.Locale(language).maximize();
  return {
    title: { absolute: title },
    description,
    alternates: { canonical, languages: languageAlternates(path) },
    openGraph: {
      type: isHome ? "website" : "article", siteName: siteConfig.name,
      title, description, url: canonical, locale: `${locale.language}_${locale.region}`,
      images: ["/logo.png"],
    },
    twitter: { card: "summary", title, description, images: ["/logo.png"] },
  };
}
