'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';

export function StitchInteractions() {
  const router = useRouter();

  useEffect(() => {
    const onClick = (event: MouseEvent) => {
      const target = event.target as HTMLElement;
      const menuToggle = target.closest('#menuToggle');
      if (menuToggle) {
        const drawer = document.getElementById('mobileDrawer');
        drawer?.classList.toggle('hidden');
        drawer?.classList.toggle('flex');
        return;
      }
      const retry = target.closest('[data-stitch-retry], button');
      if (retry?.textContent?.match(/Retry Page|Try Reconnecting/i)) {
        window.location.reload();
        return;
      }
      const anchor = target.closest('a');
      const href = anchor?.getAttribute('href');
      if (href?.startsWith('/') && !href.startsWith('/journeysync.apk')) {
        event.preventDefault();
        router.push(href);
      }
    };

    const onSubmit = async (event: SubmitEvent) => {
      const form = event.target as HTMLFormElement;
      if (form.id !== 'contactForm') return;
      event.preventDefault();
      const feedback = document.getElementById('formFeedback');
      const submit = form.querySelector<HTMLButtonElement>('button[type="submit"]');
      submit?.setAttribute('disabled', 'true');
      if (feedback) {
        feedback.textContent = 'Sending…';
        feedback.classList.remove('hidden', 'text-error', 'text-success');
        feedback.classList.add('text-on-surface-variant');
      }
      try {
        const response = await fetch('/api/contact', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            name: form.querySelector<HTMLInputElement>('#name')?.value,
            email: form.querySelector<HTMLInputElement>('#email')?.value,
            topic: form.querySelector<HTMLSelectElement>('#topic')?.value,
            message: form.querySelector<HTMLTextAreaElement>('#message')?.value,
          }),
        });
        const payload = (await response.json()) as { message?: string };
        if (!response.ok) throw new Error(payload.message || 'Message delivery is unavailable.');
        form.reset();
        if (feedback) {
          feedback.textContent = 'Message sent.';
          feedback.classList.replace('text-on-surface-variant', 'text-success');
        }
      } catch (error) {
        if (feedback) {
          feedback.textContent = error instanceof Error ? error.message : 'Message delivery is unavailable.';
          feedback.classList.replace('text-on-surface-variant', 'text-error');
        }
      } finally {
        submit?.removeAttribute('disabled');
      }
    };

    document.addEventListener('click', onClick);
    document.addEventListener('submit', onSubmit);
    return () => {
      document.removeEventListener('click', onClick);
      document.removeEventListener('submit', onSubmit);
    };
  }, [router]);

  return null;
}
