// Public site configuration. NEXT_PUBLIC_* values are inlined at build time,
// so each variable must be referenced directly (no dynamic lookups).

// The apex (simpleshrink.com) redirects here, so www is the one canonical host.
const productionUrl = "https://www.simpleshrink.com";
const rawUrl =
  process.env.NEXT_PUBLIC_SITE_URL ||
  (process.env.NODE_ENV === "production" ? productionUrl : "http://localhost:3000");

export const siteConfig = {
  name: process.env.NEXT_PUBLIC_APP_NAME || "SimpleShrink",
  /** The full App Store name. Used where the listing is named: page title, app schema, llms.txt. */
  storeName: "SimpleShrink: Storage Cleaner",
  /** Canonical origin with no trailing slash. Used for canonicals, sitemap, and schema. */
  url: rawUrl.replace(/\/+$/, ""),
  tagline: "Free up iPhone storage without deleting your memories",
  description:
    "An iPhone app that frees up storage without deleting your memories: it shrinks 4K videos, trims long recordings, keeps Live Photos as stills, and re-saves bloated screenshots.",
  /** The live App Store listing (approved 2026-12-03). */
  appStoreId: "6835211985",
  appStoreUrl: process.env.NEXT_PUBLIC_APP_STORE_URL || "https://apps.apple.com/us/app/simpleshrink-storage-cleaner/id6835211985",
  /** App Store Connect provider token, used to attribute installs to pages. */
  appStoreProviderToken: process.env.NEXT_PUBLIC_APP_STORE_PROVIDER_TOKEN || "",
  locale: "en_US",
  /**
   * Where people reach a human for support, privacy and legal requests. Shown
   * on /support, /privacy and /terms. Can be overridden for a deployment.
   */
  supportEmail: process.env.NEXT_PUBLIC_SUPPORT_EMAIL || "hello.simpleshrink@gmail.com",
  /** Date /privacy and /terms last changed. Update it with any change to either page. */
  legalUpdated: "2026-12-03",
};

export function absoluteUrl(path = "/") {
  return `${siteConfig.url}${path.startsWith("/") ? path : `/${path}`}`;
}

/**
 * App Store link tagged with an App Store Connect campaign token, so App
 * Analytics can show which page drove each install. Campaign tokens are
 * limited to 40 characters.
 */
export function appStoreLink(campaign: string) {
  const url = new URL(siteConfig.appStoreUrl);
  if (siteConfig.appStoreProviderToken) {
    url.searchParams.set("pt", siteConfig.appStoreProviderToken);
    url.searchParams.set("ct", campaign.slice(0, 40));
    url.searchParams.set("mt", "8");
  }
  return url.toString();
}
