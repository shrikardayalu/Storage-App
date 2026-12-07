import { SiteDocument } from "@/app/site-document";
import NotFound from "./(english)/not-found";
import { siteConfig } from "@/lib/site";

export const metadata = {
  metadataBase: new URL(siteConfig.url),
  title: `Page not found | ${siteConfig.name}`,
};

export default function GlobalNotFound() {
  return <SiteDocument><NotFound /></SiteDocument>;
}
