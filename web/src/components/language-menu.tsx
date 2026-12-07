import { languages, localizedPath, type Language, type TranslatedPath } from "@/lib/locales";

export function LanguageMenu({ language, path, label }: {
  language: Language; path: TranslatedPath; label: string;
}) {
  return (
    <details className="relative w-fit text-sm">
      <summary className="cursor-pointer rounded-full border border-current px-4 py-2 font-semibold">
        {label} · <bdi>{languages[language]}</bdi>
      </summary>
      <ul className="absolute end-0 z-50 mt-2 grid max-h-[65vh] w-64 max-w-[85vw] grid-cols-2 gap-1 overflow-y-auto rounded-xl border border-hairline bg-paper p-2 text-ink shadow-lg">
        {(Object.keys(languages) as Language[]).map((code) => (
          <li key={code}>
            <a href={localizedPath(code, path)} lang={code} hrefLang={code}
              aria-current={language === code ? "page" : undefined}
              className="block rounded-lg px-2 py-1.5 hover:bg-mint-soft aria-[current=page]:font-bold">
              <bdi>{languages[code]}</bdi>
            </a>
          </li>
        ))}
      </ul>
    </details>
  );
}
