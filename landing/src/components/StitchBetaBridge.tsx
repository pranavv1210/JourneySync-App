'use client';

import { useEffect, useState } from 'react';
import dynamic from 'next/dynamic';

const JoinBetaModal = dynamic(
  () => import('@/components/modals/JoinBetaModal').then((module) => module.JoinBetaModal),
  {
    ssr: false,
    loading: () => (
      <div className="app-modal-overlay fixed inset-0 z-[100] grid place-items-center bg-black/60 p-4 backdrop-blur-sm" role="status">
        <div className="rounded-2xl border border-white/15 bg-surface-container px-6 py-4 font-label text-on-surface shadow-2xl">Opening beta signup…</div>
      </div>
    ),
  },
);

export function StitchBetaBridge() {
  const [isOpen, setIsOpen] = useState(false);

  useEffect(() => {
    const open = () => setIsOpen(true);
    window.addEventListener('journeysync:open-beta', open);
    return () => window.removeEventListener('journeysync:open-beta', open);
  }, []);

  return isOpen ? <JoinBetaModal isOpen onClose={() => setIsOpen(false)} /> : null;
}
