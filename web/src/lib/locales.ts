import { absoluteUrl } from "@/lib/site";

export const guidePath = "/guides/video-too-large-to-send-iphone";
export type TranslatedPath = "/" | typeof guidePath;

export const languages = {
  en: "English",
  "es": "Español",
  "fr": "Français",
  "de": "Deutsch",
  "it": "Italiano",
  "pt-BR": "Português (Brasil)",
  "nl": "Nederlands",
  "pl": "Polski",
  "uk": "Українська",
  "ru": "Русский",
  "tr": "Türkçe",
  "ar": "العربية",
  "hi": "हिन्दी",
  "bn": "বাংলা",
  "id": "Bahasa Indonesia",
  "vi": "Tiếng Việt",
  "th": "ไทย",
  "ja": "日本語",
  "ko": "한국어",
  "zh-Hans": "简体中文",
  "zh-Hant": "繁體中文",
} as const;

export type Language = keyof typeof languages;
export type Translation = Exclude<Language, "en">;
export const translations = (Object.keys(languages) as Language[]).filter(
  (language): language is Translation => language !== "en",
);

export function localizedPath(language: Language, path: TranslatedPath) {
  if (language === "en") return path;
  return `/${language.toLowerCase()}${path === "/" ? "" : path}`;
}

export function languageAlternates(path: TranslatedPath) {
  return {
    ...Object.fromEntries((Object.keys(languages) as Language[]).map((code) => [
      code, absoluteUrl(localizedPath(code, path)),
    ])),
    "x-default": absoluteUrl(path),
  };
}
