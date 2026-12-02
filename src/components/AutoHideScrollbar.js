"use client";

import { useEffect, useRef } from 'react';

const HIDE_DELAY_MS = 850;
const MIN_THUMB_PX = 36;

export function computeScrollbarMetrics(scrollY, scrollHeight, clientHeight, trackHeight) {
  const maxScroll = Math.max(0, scrollHeight - clientHeight);
  if (maxScroll <= 1 || trackHeight <= 0 || scrollHeight <= 0) {
    return { scrollable: false, thumbHeight: 0, thumbOffset: 0 };
  }
  const ratio = Math.min(1, clientHeight / scrollHeight);
  const thumbHeight = Math.max(MIN_THUMB_PX, Math.min(trackHeight, Math.round(ratio * trackHeight)));
  const maxOffset = Math.max(0, trackHeight - thumbHeight);
  const progress = Math.min(1, Math.max(0, scrollY / maxScroll));
  return {
    scrollable: true,
    thumbHeight,
    thumbOffset: Math.round(progress * maxOffset),
  };
}

export default function AutoHideScrollbar() {
  const trackRef = useRef(null);
  const thumbRef = useRef(null);
  const hideTimerRef = useRef(null);
  const hoveringRef = useRef(false);
  const dragRef = useRef(null);

  useEffect(() => {
    const clearHideTimer = () => {
      if (hideTimerRef.current) {
        clearTimeout(hideTimerRef.current);
        hideTimerRef.current = null;
      }
    };

    const scheduleHide = () => {
      clearHideTimer();
      if (hoveringRef.current || dragRef.current) return;
      hideTimerRef.current = setTimeout(() => {
        if (trackRef.current && !hoveringRef.current && !dragRef.current) {
          trackRef.current.dataset.visible = 'false';
        }
      }, HIDE_DELAY_MS);
    };

    const sync = (show) => {
      const track = trackRef.current;
      const thumb = thumbRef.current;
      if (!track || !thumb) return;
      if (document.body.style.overflow === 'hidden') {
        clearHideTimer();
        track.dataset.visible = 'false';
        return;
      }
      const { scrollable, thumbHeight, thumbOffset } = computeScrollbarMetrics(
        window.scrollY,
        document.documentElement.scrollHeight,
        window.innerHeight,
        track.clientHeight
      );
      if (!scrollable) {
        clearHideTimer();
        track.dataset.visible = 'false';
        return;
      }
      thumb.style.height = `${thumbHeight}px`;
      thumb.style.transform = `translate3d(0, ${thumbOffset}px, 0)`;
      if (show) {
        track.dataset.visible = 'true';
        scheduleHide();
      }
    };

    const onScroll = () => sync(true);
    const onResize = () => sync(trackRef.current?.dataset.visible === 'true');

    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onResize, { passive: true });
    return () => {
      clearHideTimer();
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onResize);
    };
  }, []);

  const handleThumbEnter = () => {
    hoveringRef.current = true;
    if (hideTimerRef.current) {
      clearTimeout(hideTimerRef.current);
      hideTimerRef.current = null;
    }
  };

  const handleThumbLeave = () => {
    hoveringRef.current = false;
    if (!dragRef.current && trackRef.current?.dataset.visible === 'true') {
      if (hideTimerRef.current) clearTimeout(hideTimerRef.current);
      hideTimerRef.current = setTimeout(() => {
        if (trackRef.current && !hoveringRef.current && !dragRef.current) {
          trackRef.current.dataset.visible = 'false';
        }
      }, HIDE_DELAY_MS);
    }
  };

  const handlePointerDown = (event) => {
    const track = trackRef.current;
    const thumb = thumbRef.current;
    if (!track || !thumb) return;
    event.preventDefault();
    thumb.setPointerCapture?.(event.pointerId);
    const trackHeight = track.clientHeight;
    const thumbHeight = thumb.offsetHeight;
    const maxOffset = Math.max(1, trackHeight - thumbHeight);
    const maxScroll = Math.max(0, document.documentElement.scrollHeight - window.innerHeight);
    dragRef.current = {
      pointerId: event.pointerId,
      startY: event.clientY,
      startScrollY: window.scrollY,
      scrollPerPx: maxScroll / maxOffset,
    };
    track.dataset.dragging = 'true';
  };

  const handlePointerMove = (event) => {
    const drag = dragRef.current;
    if (!drag || drag.pointerId !== event.pointerId) return;
    const nextY = drag.startScrollY + (event.clientY - drag.startY) * drag.scrollPerPx;
    window.scrollTo({ top: nextY, behavior: 'instant' });
  };

  const handlePointerUp = (event) => {
    const drag = dragRef.current;
    if (!drag || drag.pointerId !== event.pointerId) return;
    dragRef.current = null;
    if (trackRef.current) trackRef.current.dataset.dragging = 'false';
    handleThumbLeave();
  };

  return (
    <div ref={trackRef} className="page-overlay-scrollbar" data-visible="false" aria-hidden="true">
      <div
        ref={thumbRef}
        className="page-overlay-scrollbar-thumb"
        onMouseEnter={handleThumbEnter}
        onMouseLeave={handleThumbLeave}
        onPointerDown={handlePointerDown}
        onPointerMove={handlePointerMove}
        onPointerUp={handlePointerUp}
        onPointerCancel={handlePointerUp}
      />
    </div>
  );
}
