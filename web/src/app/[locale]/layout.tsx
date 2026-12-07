import { AppIcon } from "@/components/app-icon";
import Link from "next/link";
import { SiteDocument } from "@/app/site-document";
import { getTranslation } from "@/lib/localized-content";
import { localizedPath, translations } from "@/lib/locales";
import { siteConfig } from "@/lib/site";
export { siteMetadata as metadata, viewport } from "@/app/site-document";

export function generateStaticParams() {
  return translations.map((language) => ({ locale: language.toLowerCase() }));
}

export default async function LocalizedLayout({ children, params }: LayoutProps<"/[locale]">) {
  const { language, copy } = getTranslation((await params).locale);
  return (
    <SiteDocument language={language} skipLabel={copy.skip}>
      {children}
      <footer className="mt-auto border-t border-hairline">
        <div className="mx-auto flex max-w-5xl flex-wrap items-center justify-between gap-4 px-5 py-8">
          <a href={localizedPath(language, "/")} className="flex items-center gap-2 font-bold">
            <AppIcon src="/logo.png" size={28} /> {siteConfig.name}
          </a>
          <div lang="en" dir="ltr" className="flex flex-wrap gap-4 text-sm underline">
            <Link href="/support" hrefLang="en">Support (English)</Link>
            <Link href="/privacy" hrefLang="en">Privacy (English)</Link>
            <Link href="/terms" hrefLang="en">Terms (English)</Link>
          </div>
        </div>
      </footer>
    </SiteDocument>
  );
}
