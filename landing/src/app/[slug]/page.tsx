import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { StitchPage } from '@/components/StitchPage';
import { metadataForRoute, stitchRoutes, type StitchRoute } from '@/lib/stitch-pages';

type Props = { params: Promise<{ slug: string }> };

export const dynamicParams = false;

export function generateStaticParams() {
  return Object.keys(stitchRoutes).map((route) => ({ slug: route.slice(1) }));
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const route = `/${(await params).slug}`;
  const details = metadataForRoute(route);
  if (!details) return {};
  const duplicateMarketingRoutes = new Set(['/about', '/faq', '/features', '/how-it-works', '/safety']);
  const utilityRoutes = new Set(['/403', '/404', '/500', '/maintenance', '/offline']);
  return {
    ...details,
    alternates: { canonical: duplicateMarketingRoutes.has(route) ? '/' : route },
    robots: duplicateMarketingRoutes.has(route) || utilityRoutes.has(route) ? { index: false, follow: true } : undefined,
  };
}

export default async function StaticStitchRoute({ params }: Props) {
  const route = `/${(await params).slug}` as StitchRoute;
  const reference = stitchRoutes[route];
  if (!reference) notFound();
  return <StitchPage reference={reference} />;
}
