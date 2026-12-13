'use client';

import { useEffect, useState } from 'react';
import { JoinBetaModal } from '@/components/modals/JoinBetaModal';

export function StitchBetaBridge() {
  const [isOpen, setIsOpen] = useState(false);

  useEffect(() => {
    const open = () => setIsOpen(true);
    window.addEventListener('journeysync:open-beta', open);
    return () => window.removeEventListener('journeysync:open-beta', open);
  }, []);

  return <JoinBetaModal isOpen={isOpen} onClose={() => setIsOpen(false)} />;
}
