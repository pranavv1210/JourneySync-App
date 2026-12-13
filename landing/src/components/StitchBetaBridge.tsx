'use client';

import { useEffect, useState } from 'react';
import dynamic from 'next/dynamic';

const modalModulePromise = import('@/components/modals/JoinBetaModal');
const JoinBetaModal = dynamic(
  () => modalModulePromise.then((module) => module.JoinBetaModal),
  { ssr: false, loading: () => null },
);

type BetaRuntimeWindow = Window & {
  __journeySyncBetaRequested?: boolean;
};

export function StitchBetaBridge() {
  const [isOpen, setIsOpen] = useState(false);

  useEffect(() => {
    const runtimeWindow = window as BetaRuntimeWindow;
    const open = () => {
      runtimeWindow.__journeySyncBetaRequested = false;
      setIsOpen(true);
    };
    window.addEventListener('journeysync:open-beta', open);
    if (runtimeWindow.__journeySyncBetaRequested) {
      open();
    }
    return () => window.removeEventListener('journeysync:open-beta', open);
  }, []);

  return isOpen ? <JoinBetaModal isOpen onClose={() => setIsOpen(false)} /> : null;
}
