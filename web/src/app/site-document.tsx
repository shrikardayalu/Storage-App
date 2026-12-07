import type { Metadata, Viewport } from "next";
import { Gochi_Hand, Hanken_Grotesk, Schibsted_Grotesk } from "next/font/google";
import { Analytics } from "@vercel/analytics/next";
import { JsonLd } from "@/components/json-ld";
import { RevealObserver } from "@/components/reveal-observer";
import { graph, organizationSchema, websiteSchema } from "@/lib/schema";
import { siteConfig } from "@/lib/site";
import "./globals.css";

const display = Schibsted_Grotesk({ variable: "--font-schibsted", subsets: ["latin"] });
const body = Hanken_Grotesk({ variable: "--font-hanken", subsets: ["latin"] });
const hand = Gochi_Hand({ variable: "--font-gochi", subsets: ["latin"], weight: "400" });

// Runs before first paint: applies a saved theme, defaulting to light even if storage is blocked.
const THEME_SCRIPT = `document.documentElement.classList.add('js');var t='light';try{var s=localStorage.getItem('theme');if(s==='light'||s==='dark')t=s}catch(e){}document.documentElement.dataset.theme=t`;

export const siteMetadata: Metadata = {
  metadataBase: new URL(siteConfig.url),
  title: {
    default: `${siteConfig.storeName} for iPhone`,
    template: `%s | ${siteConfig.name}`,
  },
  description: siteConfig.description,
  applicationName: siteConfig.name,
  // Each page sets its own canonical; a layout-level one would leak onto 404s.
  alternates: {
    types: { "application/rss+xml": [{ url: "/guides/feed.xml", title: `${siteConfig.name} Guides` }] },
  },
  openGraph: {
    type: "website",
    siteName: siteConfig.name,
    locale: siteConfig.locale,
    images: ["/opengraph-image"],
  },
  twitter: { card: "summary_large_image" },
  robots: {
    index: true,
    follow: true,
    googleBot: { index: true, follow: true, "max-image-preview": "large", "max-snippet": -1 },
  },
  formatDetection: { telephone: false },
  // Safari on iPhone shows its "Open / Get" banner for the app.
  itunes: { appId: siteConfig.appStoreId },
};

export const viewport: Viewport = {
  themeColor: "#F4F1EA",
};

export function SiteDocument({
  children, language = "en", skipLabel = "Skip to content",
}: {
  children: React.ReactNode;
  language?: string;
  skipLabel?: string;
}) {
  return (
    <html
      lang={language}
      dir={language === "ar" ? "rtl" : "ltr"}
      data-theme="light"
      data-scroll-behavior="smooth"
      className={`${display.variable} ${body.variable} ${hand.variable} h-full antialiased`}
      suppressHydrationWarning
    >
      <head>
        {/* Without JS, content stays visible in the default light theme. */}
        <script dangerouslySetInnerHTML={{ __html: THEME_SCRIPT }} />
      </head>
      <body className="flex min-h-full flex-col">
        <a
          href="#main"
          className="sr-only z-50 rounded-full bg-ink px-4 py-2 text-paper focus:not-sr-only focus:fixed focus:top-3 focus:left-3"
        >
          {skipLabel}
        </a>
        {children}
        <Analytics />
        <RevealObserver />
        <JsonLd data={graph(organizationSchema(), websiteSchema())} />
      </body>
    </html>
  );
}
