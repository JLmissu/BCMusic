import assert from 'node:assert/strict';
import test from 'node:test';
import { loadModule } from './helpers.mjs';
import { createHookHarness, deferredFetch, findAll, textContent, settle } from './ui-harness.mjs';

test('lyrics cancel the previous recording request and only show the current recording response', async () => {
  const harness = createHookHarness();
  const deferred = deferredFetch();
  const { default: Panel } = await loadModule('src/components/LyricsPanel.js', { react: harness.react }, {
    fetch: deferred.fetch, window: { matchMedia: () => ({ matches: false }) },
  });
  let props = { song: { id: 'A', title: 'Song A', artist: 'Artist' }, duration: 180, currentTime: 0, language: 'en' };
  harness.render(Panel, props); harness.flushEffects();
  props = { ...props, song: { id: 'B', title: 'Song B', artist: 'Artist' } };
  harness.render(Panel, props); harness.flushEffects();
  deferred.requests[0].resolve({ status: 'plain', plainLyrics: 'Old recording', lines: [] });
  deferred.requests[1].resolve({ status: 'synced', plainLyrics: 'Current recording', lines: [{ time: 1, text: 'Current recording' }] });
  await settle();
  const tree = harness.render(Panel, props);
  assert.ok(textContent(tree).includes('Current recording'));
  assert.equal(textContent(tree).includes('Old recording'), false);
  harness.unmount();
});

test('timed lyric lines follow actual timestamps and seek through the existing player event', async () => {
  const harness = createHookHarness();
  const deferred = deferredFetch();
  const events = [];
  const { default: Panel } = await loadModule('src/components/LyricsPanel.js', { react: harness.react }, {
    fetch: deferred.fetch,
    window: { matchMedia: () => ({ matches: true }), dispatchEvent: event => events.push(event) },
    CustomEvent,
  });
  const props = { song: { id: 'A', title: 'Song', artist: 'Artist' }, duration: 180, currentTime: 3, language: 'en' };
  harness.render(Panel, props); harness.flushEffects();
  deferred.requests[0].resolve({ status: 'synced', plainLyrics: 'First\nSecond', lines: [{ time: 1, text: 'First' }, { time: 4, text: 'Second' }] });
  await settle();
  const tree = harness.render(Panel, props);
  const lines = findAll(tree, node => node.type === 'button' && node.props.className?.includes('focus-lyric-line'));
  assert.equal(lines[0].props['aria-current'], 'true');
  assert.equal(lines[1].props['aria-current'], undefined);
  lines[1].props.onClick();
  assert.equal(events[0].type, 'bcmusic:seekto');
  assert.equal(events[0].detail.time, 4);
  harness.unmount();
});

test('backup lyrics show trusted source attribution and stay plain text', async () => {
  const harness = createHookHarness();
  const deferred = deferredFetch();
  const { default: Panel } = await loadModule('src/components/LyricsPanel.js', { react: harness.react }, { fetch: deferred.fetch });
  const props = { song: { id: 'A', title: 'Song', artist: 'Artist' }, duration: 180, currentTime: 3, language: 'vi' };
  harness.render(Panel, props); harness.flushEffects();
  deferred.requests[0].resolve({ status: 'plain', source: 'lyrics.ovh', plainLyrics: 'Original backup test text <script>text</script>', lines: [] });
  await settle();
  const tree = harness.render(Panel, props);
  const link = findAll(tree, node => node.type === 'a')[0];
  assert.equal(link?.props.href, 'https://lyrics.ovh');
  assert.ok(textContent(tree).includes('lyrics.ovh'));
  assert.ok(textContent(tree).includes('<script>text</script>'));
  assert.equal(findAll(tree, node => node.props?.className?.includes('focus-lyric-line')).length, 0);
  assert.equal(findAll(tree, node => node.props?.dangerouslySetInnerHTML).length, 0);
  harness.unmount();
});

test('clicking a lyric line keeps auto-follow active while wheel scrolling pauses temporarily and auto-resumes', async () => {
  const harness = createHookHarness();
  const deferred = deferredFetch();
  const events = [];
  const timers = [];
  const { default: Panel } = await loadModule('src/components/LyricsPanel.js', { react: harness.react }, {
    fetch: deferred.fetch,
    window: { matchMedia: () => ({ matches: true }), dispatchEvent: event => events.push(event) },
    CustomEvent,
    setTimeout: (fn, ms) => { const entry = { fn, ms, cleared: false }; timers.push(entry); return entry; },
    clearTimeout: entry => { if (entry) entry.cleared = true; },
  });

  const props = { song: { id: 'A', title: 'Song', artist: 'Artist' }, duration: 180, currentTime: 3, language: 'en' };
  harness.render(Panel, props); harness.flushEffects();
  deferred.requests[0].resolve({
    status: 'synced',
    plainLyrics: 'First\nSecond',
    lines: [{ time: 1, text: 'First' }, { time: 4, text: 'Second' }],
  });
  await settle();

  let tree = harness.render(Panel, props);
  const findFollow = node => findAll(node, n => n.type === 'button' && textContent(n) === 'Follow lyrics')[0];
  const findScroll = node => findAll(node, n => n.type === 'div' && n.props?.className === 'focus-lyrics-scroll')[0];
  const findLines = node => findAll(node, n => n.type === 'button' && n.props.className?.includes('focus-lyric-line'));

  assert.equal(findFollow(tree).props['aria-pressed'], true);

  // Mouse-clicking a lyric line fires focus (without :focus-visible) then click -> follow stays ON.
  const lineButtons = findLines(tree);
  lineButtons[1].props.onFocus({ currentTarget: { matches: () => false } });
  lineButtons[1].props.onClick();
  tree = harness.render(Panel, props);
  assert.equal(findFollow(tree).props['aria-pressed'], true);
  assert.equal(events.at(-1)?.detail?.time, 4);

  // Wheel scrolling pauses follow temporarily, then auto-resumes after 4s idle.
  findScroll(tree).props.onWheel();
  tree = harness.render(Panel, props);
  assert.equal(findFollow(tree).props['aria-pressed'], false);
  const resumeTimer = timers.find(t => !t.cleared && t.ms === 4000);
  assert.ok(resumeTimer, 'wheel scroll must schedule an auto-resume timer');
  resumeTimer.fn();
  tree = harness.render(Panel, props);
  assert.equal(findFollow(tree).props['aria-pressed'], true);

  // Explicitly clicking Follow lyrics OFF stays pinned OFF even after wheel scroll.
  findFollow(tree).props.onClick();
  tree = harness.render(Panel, props);
  assert.equal(findFollow(tree).props['aria-pressed'], false);
  const countBeforeWheel = timers.length;
  findScroll(tree).props.onWheel();
  assert.equal(timers.length, countBeforeWheel, 'explicitly disabling Follow lyrics must stay off without auto-resume');

  // Clicking a lyric line again re-enables auto-follow.
  findLines(tree)[0].props.onClick();
  tree = harness.render(Panel, props);
  assert.equal(findFollow(tree).props['aria-pressed'], true);
  harness.unmount();
});
