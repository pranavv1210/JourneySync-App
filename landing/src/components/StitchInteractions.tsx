'use client';

import { useEffect } from 'react';

function scrollToHash(hash: string, updateHistory = true) {
  const id = decodeURIComponent(hash.replace(/^#/, '')) || 'home';
  const candidates = [...document.querySelectorAll<HTMLElement>(`[data-section-key="${CSS.escape(id)}"]`)];
  const target = candidates.find((element) => element.offsetParent !== null) ?? document.getElementById(id);
  if (!target) return false;
  target.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth', block: 'start' });
  document.querySelectorAll<HTMLAnchorElement>('a[href^="#"]').forEach((link) => {
    const active = link.getAttribute('href') === `#${id}`;
    link.classList.toggle('is-active', active);
    if (active) link.setAttribute('aria-current', 'location'); else link.removeAttribute('aria-current');
  });
  if (updateHistory && location.hash !== `#${id}`) history.pushState(null, '', `#${id}`);
  return true;
}

export function StitchInteractions() {
  useEffect(() => {
    const drawer = document.getElementById('mobileDrawer');
    const menuToggle = document.getElementById('menuToggle');
    const headers = [...document.querySelectorAll<HTMLElement>('[data-site-header]')];
    const announcements = [...document.querySelectorAll<HTMLElement>('[data-announcement-banner]')];
    const sections = [...document.querySelectorAll<HTMLElement>('[data-home-section]')];
    const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');

    const setMenu = (open: boolean) => {
      if (open && drawer) {
        const header = menuToggle?.closest('header');
        drawer.style.setProperty('--drawer-top', `${Math.ceil(header?.getBoundingClientRect().bottom ?? 72) + 4}px`);
      }
      drawer?.classList.toggle('hidden', !open);
      drawer?.classList.toggle('flex', open);
      drawer?.classList.toggle('is-open', open);
      menuToggle?.setAttribute('aria-expanded', String(open));
      menuToggle?.setAttribute('aria-label', open ? 'Close navigation' : 'Open navigation');
      const icon = menuToggle?.querySelector('.material-symbols-outlined');
      if (icon) icon.textContent = open ? 'close' : 'menu';
      document.body.classList.toggle('menu-open', open);
    };

    menuToggle?.setAttribute('aria-expanded', 'false');
    menuToggle?.setAttribute('aria-controls', 'mobileDrawer');

    let frame = 0;
    const onScroll = () => {
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        const pastTop = scrollY > 24;
        headers.forEach((header) => header.classList.toggle('is-scrolled', pastTop));
        announcements.forEach((announcement) => announcement.classList.toggle('is-past-top', pastTop));
        const visibleSections = sections.filter((section) => section.offsetParent !== null);
        const current = visibleSections
          .filter((section) => section.getBoundingClientRect().bottom > 96)
          .sort((a, b) => Math.abs(a.getBoundingClientRect().top - 96) - Math.abs(b.getBoundingClientRect().top - 96))[0];
        const hashKey = decodeURIComponent(location.hash.replace(/^#/, ''));
        const hashTarget = visibleSections.find((section) => section.dataset.sectionKey === hashKey);
        const hashRect = hashTarget?.getBoundingClientRect();
        const hashIsVisible = Boolean(
          hashRect && hashRect.top >= 0 && hashRect.top < innerHeight,
        );
        const key = hashTarget && hashIsVisible ? hashKey : current?.dataset.sectionKey;
        if (key) {
          document.querySelectorAll<HTMLAnchorElement>('a[href^="#"]').forEach((link) => {
            const active = link.getAttribute('href') === `#${key}`;
            link.classList.toggle('is-active', active);
            if (active) link.setAttribute('aria-current', 'location'); else link.removeAttribute('aria-current');
          });
        }
        if (!reducedMotion.matches && innerWidth >= 1024) {
          document.documentElement.style.setProperty('--scroll-depth', `${Math.min(scrollY * 0.055, 48)}px`);
        }
      });
    };

    const onClick = (event: MouseEvent) => {
      const target = event.target as HTMLElement;
      const pin = target.closest<HTMLElement>('[data-demo-rider]');
      if (pin) {
        const demo = pin.closest('figure');
        demo?.querySelectorAll('[data-demo-rider]').forEach((rider) => rider.setAttribute('aria-pressed', String(rider === pin)));
        const status = demo?.querySelector('[data-demo-rider-status]');
        if (status) status.textContent = `${pin.dataset.riderName} · ${pin.dataset.riderDetail}`;
        return;
      }
      if (target.closest('[data-open-beta]')) {
        setMenu(false);
        if (event.defaultPrevented) return;
        event.preventDefault();
        window.dispatchEvent(new Event('journeysync:open-beta'));
        return;
      }
      if (target.closest('#menuToggle')) {
        event.preventDefault();
        setMenu(!drawer?.classList.contains('is-open'));
        return;
      }
      const retry = target.closest('[data-stitch-retry], button');
      if (retry?.textContent?.match(/Retry Page|Try Reconnecting/i)) {
        location.reload();
        return;
      }
      const anchor = target.closest('a');
      const href = anchor?.getAttribute('href');
      if (href?.startsWith('#')) {
        event.preventDefault();
        if (scrollToHash(href)) setMenu(false);
        return;
      }
    };

    const onPopState = () => { if (location.hash) scrollToHash(location.hash, false); };
    const onKeyDown = (event: KeyboardEvent) => { if (event.key === 'Escape') setMenu(false); };
    const onOpenBeta = () => setMenu(false);
    const onResize = () => setMenu(false);
    const onSubmit = async (event: SubmitEvent) => {
      const form = event.target as HTMLFormElement;
      if (form.id !== 'contactForm') return;
      event.preventDefault();
      const feedback = document.getElementById('formFeedback');
      const submit = form.querySelector<HTMLButtonElement>('button[type="submit"]');
      submit?.setAttribute('disabled', 'true');
      if (feedback) { feedback.textContent = 'Sending…'; feedback.classList.remove('hidden', 'text-error', 'text-success'); feedback.classList.add('text-on-surface-variant'); }
      try {
        const response = await fetch('/api/contact', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ name: form.querySelector<HTMLInputElement>('#name')?.value, email: form.querySelector<HTMLInputElement>('#email')?.value, topic: form.querySelector<HTMLSelectElement>('#topic')?.value, message: form.querySelector<HTMLTextAreaElement>('#message')?.value }) });
        const payload = (await response.json()) as { message?: string };
        if (!response.ok) throw new Error(payload.message || 'Message delivery is unavailable.');
        form.reset();
        if (feedback) { feedback.textContent = 'Message sent.'; feedback.classList.replace('text-on-surface-variant', 'text-success'); }
      } catch (error) {
        if (feedback) { feedback.textContent = error instanceof Error ? error.message : 'Message delivery is unavailable.'; feedback.classList.replace('text-on-surface-variant', 'text-error'); }
      } finally { submit?.removeAttribute('disabled'); }
    };

    document.addEventListener('click', onClick);
    document.addEventListener('keydown', onKeyDown);
    document.addEventListener('submit', onSubmit);
    addEventListener('scroll', onScroll, { passive: true });
    addEventListener('popstate', onPopState);
    addEventListener('journeysync:open-beta', onOpenBeta);
    addEventListener('resize', onResize);
    onScroll();
    requestAnimationFrame(() => { if (location.hash) scrollToHash(location.hash, false); });
    return () => {
      document.removeEventListener('click', onClick); document.removeEventListener('keydown', onKeyDown); document.removeEventListener('submit', onSubmit);
      removeEventListener('scroll', onScroll); removeEventListener('popstate', onPopState);
      removeEventListener('journeysync:open-beta', onOpenBeta);
      removeEventListener('resize', onResize);
      if (frame) cancelAnimationFrame(frame);
      document.body.classList.remove('menu-open');
    };
  }, []);

  return null;
}
