import { SiteDocument } from "@/app/site-document";
export { siteMetadata as metadata, viewport } from "@/app/site-document";

export default function EnglishLayout({ children }: LayoutProps<"/">) {
  return <SiteDocument>{children}</SiteDocument>;
}
