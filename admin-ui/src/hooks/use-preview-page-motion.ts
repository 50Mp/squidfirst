import {useLayoutEffect, useRef} from 'react';

function screenKey(path: string) {
  const [pathname, query] = path.split('?');
  if (pathname !== '/store/products') return pathname;
  // Selecting a game or entering cost comparison opens a different screen at this route.
  const params = new URLSearchParams(query);
  return JSON.stringify([pathname, params.get('game') ?? '', params.get('compare') === '1']);
}

export function usePreviewPageMotion(path: string, enabled: boolean) {
  const page = useRef<HTMLElement>(null);
  const key = screenKey(path);
  useLayoutEffect(() => {
    const surface = page.current;
    if (!enabled || !surface || typeof surface.animate !== 'function'
      || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const animation = surface.animate([{opacity: 0.65}, {opacity: 1}], {
      duration: 160,
      easing: 'ease-out',
    });
    return () => animation.cancel();
  }, [key, enabled]);
  return page;
}
