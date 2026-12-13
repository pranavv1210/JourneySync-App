import type { Metadata } from 'next';
import Link from 'next/link';

export const metadata: Metadata = {
  title: 'Careers',
  description: 'Build thoughtful realtime ride coordination and safety tools with JourneySync.',
  alternates: { canonical: '/careers' },
};

const areas = [
  ['Mobile engineering', 'Flutter, Android integrations, offline-first ride state, background location, and dependable performance on real rider devices.'],
  ['Realtime and maps', 'Supabase, geospatial data, live group coordination, route planning, synchronization, and resilient network behavior.'],
  ['Product and design', 'Clear, glove-friendly interfaces that reduce distraction and make safety-critical actions understandable under pressure.'],
  ['Rider community', 'Beta operations, field testing, documentation, support, and feedback loops with motorcycle groups across India.'],
];

export default function CareersPage() {
  return (
    <main className="min-h-screen bg-surface text-on-surface">
      <header className="border-b border-outline-variant bg-surface-container-low">
        <div className="mx-auto flex min-h-20 max-w-7xl items-center justify-between gap-4 px-6">
          <Link href="/" className="flex items-center gap-3 font-display text-lg font-bold">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/logo.png" width="36" height="36" alt="JourneySync" className="rounded-full" />
            JourneySync
          </Link>
          <Link href="/download" className="rounded-xl bg-primary px-5 py-3 font-label text-sm font-bold text-on-primary transition hover:bg-primary-highlight">Download Android</Link>
        </div>
      </header>

      <section className="mx-auto grid max-w-7xl gap-12 px-6 py-20 lg:grid-cols-[1.1fr_.9fr] lg:py-28">
        <div>
          <span className="font-label text-xs font-bold uppercase tracking-[.16em] text-primary-highlight">Careers at JourneySync</span>
          <h1 className="mt-4 max-w-3xl font-display text-4xl font-bold leading-tight sm:text-6xl">Build the technology that keeps riders connected.</h1>
          <p className="mt-6 max-w-2xl text-lg leading-8 text-on-surface-variant">JourneySync is a founder-led product in active beta. We are building practical coordination, maps, realtime ride state, and safety tooling for real motorcycle journeys—not engagement features for their own sake.</p>
          <div className="mt-8 flex flex-wrap gap-3">
            <a href="mailto:journeysync.app@gmail.com?subject=Careers%20at%20JourneySync" className="rounded-xl bg-primary px-6 py-3 font-label font-bold text-on-primary hover:bg-primary-highlight">Introduce yourself</a>
            <Link href="/about" className="rounded-xl border border-outline px-6 py-3 font-label font-bold hover:bg-surface-container-high">About JourneySync</Link>
          </div>
        </div>
        <aside className="rounded-3xl border border-outline-variant bg-surface-container p-7 sm:p-9">
          <h2 className="font-display text-2xl font-bold">Current hiring status</h2>
          <p className="mt-4 leading-7 text-on-surface-variant">We do not have formal full-time openings today. We welcome concise introductions from engineers, designers, field testers, and community builders whose experience matches the work below.</p>
          <p className="mt-5 rounded-2xl bg-surface-container-high p-4 text-sm leading-6 text-on-surface-variant">Send your strongest relevant work, the role you would create for yourself, and why motorcycle mobility matters to you. Please do not send sensitive personal documents.</p>
        </aside>
      </section>

      <section className="border-y border-outline-variant bg-surface-container-low">
        <div className="mx-auto max-w-7xl px-6 py-20">
          <h2 className="font-display text-3xl font-bold">Where you could contribute</h2>
          <div className="mt-8 grid gap-5 md:grid-cols-2">
            {areas.map(([title, copy]) => <article key={title} className="rounded-2xl border border-outline-variant bg-surface-container p-6"><h3 className="font-display text-xl font-bold">{title}</h3><p className="mt-3 leading-7 text-on-surface-variant">{copy}</p></article>)}
          </div>
        </div>
      </section>

      <section className="mx-auto max-w-4xl px-6 py-20 text-center">
        <h2 className="font-display text-3xl font-bold">How we work</h2>
        <p className="mt-5 leading-8 text-on-surface-variant">We value honest product claims, small dependable releases, careful handling of rider data, direct field feedback, and interfaces that work on imperfect networks and modest phones. Safety and clarity come before novelty.</p>
        <a href="mailto:journeysync.app@gmail.com?subject=Careers%20at%20JourneySync" className="mt-8 inline-flex rounded-xl bg-primary px-6 py-3 font-label font-bold text-on-primary hover:bg-primary-highlight">journeysync.app@gmail.com</a>
      </section>

      <footer className="border-t border-outline-variant bg-surface-container-low px-6 py-6 text-center text-sm text-on-surface-variant">{'Made with \u2764\uFE0F for riders \u00B7 JourneySync'}</footer>
    </main>
  );
}
