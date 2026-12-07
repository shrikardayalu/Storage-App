import { AppIcon } from "@/components/app-icon";
import { LanguageMenu } from "@/components/language-menu";
import { localizedPath, type Translation, type TranslatedPath } from "@/lib/locales";
import { siteConfig } from "@/lib/site";

export function LocalizedHeader({ language, path, label }: {
  language: Translation; path: TranslatedPath; label: string;
}) {
  return (
    <header className="border-b border-hairline">
      <div className="mx-auto flex max-w-5xl items-center justify-between gap-3 px-5 py-3">
        <a href={localizedPath(language, "/")} className="flex items-center gap-2 font-display font-bold">
          <AppIcon src="/logo.png" size={34} /> {siteConfig.name}
        </a>
        <LanguageMenu language={language} path={path} label={label} />
      </div>
    </header>
  );
}
