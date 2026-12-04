const s = { fill: 'none', stroke: 'currentColor', strokeWidth: 1.6, strokeLinecap: 'round' as const, strokeLinejoin: 'round' as const };
export const Github = () => (
  <svg viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z"/></svg>
);
export const Copy = () => (<svg className="i-copy" viewBox="0 0 16 16" {...s} aria-hidden="true"><rect x="5" y="5" width="9" height="9" rx="2"/><path d="M11 5V3.5A1.5 1.5 0 0 0 9.5 2h-6A1.5 1.5 0 0 0 2 3.5v6A1.5 1.5 0 0 0 3.5 11H5"/></svg>);
export const Check = () => (<svg className="i-check" viewBox="0 0 16 16" {...s} strokeWidth={2} aria-hidden="true"><path d="m3 8.5 3.2 3L13 4.5"/></svg>);
export const Sun = () => (<svg className="sun" viewBox="0 0 16 16" {...s} aria-hidden="true"><circle cx="8" cy="8" r="3"/><path d="M8 1v1.5M8 13.5V15M1 8h1.5M13.5 8H15M3 3l1 1M12 12l1 1M3 13l1-1M12 4l1-1"/></svg>);
export const Moon = () => (<svg className="moon" viewBox="0 0 16 16" {...s} aria-hidden="true"><path d="M13.5 9.5A5.5 5.5 0 0 1 6.5 2.5a5.5 5.5 0 1 0 7 7Z"/></svg>);
export const Globe = () => (<svg viewBox="0 0 16 16" {...s} aria-hidden="true"><circle cx="8" cy="8" r="6.5"/><path d="M1.5 8h13M8 1.5c1.8 1.8 2.6 4 2.6 6.5S9.8 12.7 8 14.5C6.2 12.7 5.4 10.5 5.4 8S6.2 3.3 8 1.5Z"/></svg>);
export const Apple = () => (<svg viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M11.2 8.5c0-1.6 1.3-2.4 1.4-2.4-.8-1.1-2-1.3-2.4-1.3-1-.1-2 .6-2.5.6s-1.3-.6-2.2-.6C4.4 4.8 3.3 5.5 2.7 6.6c-1.2 2.1-.3 5.2.9 6.9.6.8 1.2 1.7 2.1 1.7.8 0 1.2-.5 2.2-.5s1.3.5 2.2.5 1.5-.8 2-1.7c.6-.9.9-1.8.9-1.9 0 0-1.8-.7-1.8-3.1ZM9.6 3.6c.4-.6.8-1.3.7-2.1-.7 0-1.5.5-2 1-.4.5-.8 1.3-.7 2 .8.1 1.5-.4 2-.9Z"/></svg>);
export const Arrow = () => (<svg viewBox="0 0 16 16" {...s} aria-hidden="true"><path d="M3 8h10M9 4l4 4-4 4"/></svg>);
export const Up = () => (<svg viewBox="0 0 16 16" {...s} strokeWidth={2} aria-hidden="true"><path d="M8 13V3M4 7l4-4 4 4"/></svg>);
export const Book = () => (<svg viewBox="0 0 16 16" {...s} aria-hidden="true"><path d="M2.5 3.5c1.8-.7 3.8-.7 5.5.5v9c-1.7-1.2-3.7-1.2-5.5-.5v-9ZM13.5 3.5c-1.8-.7-3.8-.7-5.5.5v9c1.7-1.2 3.7-1.2 5.5-.5v-9Z"/></svg>);
export const Menu = () => (<svg viewBox="0 0 16 16" {...s} aria-hidden="true"><path d="M2.5 5h11M2.5 11h11"/></svg>);
/** Small glyphs for the feature tiles. */
export const glyph: Record<string, JSX.Element> = {
  bell: <svg viewBox="0 0 16 16" {...s}><path d="M4 11V7a4 4 0 0 1 8 0v4l1 1.5H3L4 11ZM6.5 14h3"/></svg>,
  cup: <svg viewBox="0 0 16 16" {...s}><path d="M2.5 6h9v3.5A3.5 3.5 0 0 1 8 13H6a3.5 3.5 0 0 1-3.5-3.5V6ZM11.5 7h1a1.5 1.5 0 0 1 0 3h-1M5 2v2M8 2v2"/></svg>,
  gauge: <svg viewBox="0 0 16 16" {...s}><path d="M2.5 11a5.5 5.5 0 1 1 11 0M8 11l3-4"/></svg>,
  play: <svg viewBox="0 0 16 16" {...s}><path d="M5 3.5v9l7-4.5-7-4.5Z"/></svg>,
  puzzle: <svg viewBox="0 0 16 16" {...s}><path d="M3 5h3a1.5 1.5 0 1 1 3 0h3v3a1.5 1.5 0 1 1 0 3v2.5H3V5Z"/></svg>,
  command: <svg viewBox="0 0 16 16" {...s}><path d="M6 6V4.5A1.5 1.5 0 1 0 4.5 6H6Zm0 0h4m-4 0v4m4-4V4.5A1.5 1.5 0 1 1 11.5 6H10Zm0 0v4m0 0h1.5a1.5 1.5 0 1 1-1.5 1.5V10Zm0 0H6m0 0v1.5A1.5 1.5 0 1 1 4.5 10H6Z"/></svg>,
  agents: <svg viewBox="0 0 16 16" {...s}><rect x="2" y="3" width="12" height="10" rx="2"/><path d="m5 7 2 1.5L5 10M8.5 10.5H11"/></svg>,
  contrast: <svg viewBox="0 0 16 16" {...s}><circle cx="8" cy="8" r="5.5"/><path d="M8 2.5v11a5.5 5.5 0 0 0 0-11Z" fill="currentColor"/></svg>,
  globe: <svg viewBox="0 0 16 16" {...s}><circle cx="8" cy="8" r="6.5"/><path d="M1.5 8h13M8 1.5c1.8 1.8 2.6 4 2.6 6.5S9.8 12.7 8 14.5C6.2 12.7 5.4 10.5 5.4 8S6.2 3.3 8 1.5Z"/></svg>,
  yaml: <svg viewBox="0 0 16 16" {...s}><path d="M4 2.5h5.5L12 5v8.5H4v-11ZM6 8h4M6 10.5h3"/></svg>,
  grid: <svg viewBox="0 0 16 16" {...s}><rect x="2.5" y="3" width="3" height="10" rx="1"/><rect x="6.5" y="3" width="3" height="10" rx="1"/><rect x="10.5" y="3" width="3" height="10" rx="1"/></svg>,
  wrench: <svg viewBox="0 0 16 16" {...s}><path d="M10 2.5a3.5 3.5 0 0 0-3.3 4.6L2.5 11.3l2.2 2.2 4.2-4.2A3.5 3.5 0 0 0 13.5 6l-2 2-2-2 2-2A3.5 3.5 0 0 0 10 2.5Z"/></svg>,
  layers: <svg viewBox="0 0 16 16" {...s}><path d="m8 2 6 3.5L8 9 2 5.5 8 2ZM2 8.5 8 12l6-3.5M2 11.5 8 15l6-3.5"/></svg>,
  cursor: <svg viewBox="0 0 16 16" {...s}><path d="m3 2.5 9.5 4-4 1.5-1.5 4-4-9.5Z"/></svg>,
  hammer: <svg viewBox="0 0 16 16" {...s}><path d="m9 4 3 3M2.5 13.5l6-6M7 3l3-1 4 4-1 3-6-6Z"/></svg>,
};
/** The app's activity bar glyphs and the comparison rows'. */
export const act: Record<string, JSX.Element> = {
  terminal: <svg viewBox="0 0 16 16" {...s}><rect x="1.5" y="2.5" width="13" height="11" rx="2.5"/><path d="m4.5 6 2 2-2 2M8 10.5h3.5"/></svg>,
  simulator: <svg viewBox="0 0 16 16" {...s}><rect x="4" y="1.5" width="8" height="13" rx="2"/><path d="M7 3.5h2"/></svg>,
  browser: <svg viewBox="0 0 16 16" {...s}><circle cx="8" cy="8" r="6.5"/><path d="M1.5 8h13M8 1.5c1.8 1.8 2.6 4 2.6 6.5S9.8 12.7 8 14.5C6.2 12.7 5.4 10.5 5.4 8S6.2 3.3 8 1.5Z"/></svg>,
  design: <svg viewBox="0 0 16 16" {...s}><path d="m10.5 2.5 3 3-7.5 7.5H3v-3l7.5-7.5Z"/></svg>,
  qa: <svg viewBox="0 0 16 16" {...s}><path d="M6 1.5h4M7 1.5v4L3 13a1 1 0 0 0 .9 1.5h8.2A1 1 0 0 0 13 13L9 5.5v-4M4.6 10h6.8"/></svg>,
  files: <svg viewBox="0 0 16 16" {...s}><path d="M1.5 4a1.5 1.5 0 0 1 1.5-1.5h3l1.5 1.5H13A1.5 1.5 0 0 1 14.5 5.5V12A1.5 1.5 0 0 1 13 13.5H3A1.5 1.5 0 0 1 1.5 12V4Z"/></svg>,
  git: <svg viewBox="0 0 16 16" {...s}><circle cx="4.5" cy="3.5" r="1.8"/><circle cx="4.5" cy="12.5" r="1.8"/><circle cx="11.5" cy="6" r="1.8"/><path d="M4.5 5.3v5.4M11.5 7.8c0 2.5-7 1.5-7 3"/></svg>,
  skills: <svg viewBox="0 0 16 16" {...s}><path d="m8 2 6 3.2L8 8.4 2 5.2 8 2ZM4 6.5v3.7c1.2 1.2 2.6 1.8 4 1.8s2.8-.6 4-1.8V6.5M14 5.2V9"/></svg>,
  mcp: <svg viewBox="0 0 16 16" {...s}><path d="M6 10 10 6M5 7.5 3.8 8.7a2.5 2.5 0 0 0 3.5 3.5L8.5 11M11 8.5l1.2-1.2a2.5 2.5 0 0 0-3.5-3.5L7.5 5"/></svg>,
  servers: <svg viewBox="0 0 16 16" {...s}><rect x="2" y="2.5" width="12" height="4.5" rx="1.5"/><rect x="2" y="9" width="12" height="4.5" rx="1.5"/><path d="M4.5 4.75h.01M4.5 11.25h.01"/></svg>,
  usage: <svg viewBox="0 0 16 16" {...s}><path d="M2.5 13.5h11M4.5 11V8M8 11V4.5M11.5 11V6.5"/></svg>,
  settings: <svg viewBox="0 0 16 16" {...s}><circle cx="8" cy="8" r="2.2"/><path d="M8 1.5v1.7M8 12.8v1.7M14.5 8h-1.7M3.2 8H1.5M12.6 3.4l-1.2 1.2M4.6 11.4l-1.2 1.2M12.6 12.6l-1.2-1.2M4.6 4.6 3.4 3.4"/></svg>,
  eye: <svg viewBox="0 0 16 16" {...s}><path d="M1.5 8S4 3.5 8 3.5 14.5 8 14.5 8 12 12.5 8 12.5 1.5 8 1.5 8Z"/><circle cx="8" cy="8" r="2"/></svg>,
  devices: <svg viewBox="0 0 16 16" {...s}><rect x="1.5" y="4" width="5" height="9" rx="1.2"/><rect x="8" y="2.5" width="6.5" height="10.5" rx="1.2"/></svg>,
  diff: <svg viewBox="0 0 16 16" {...s}><rect x="1.5" y="2.5" width="13" height="11" rx="2"/><path d="M8 2.5v11M4 6.5h2M5 5.5v2M10 7h2.5"/></svg>,
  bell: <svg viewBox="0 0 16 16" {...s}><path d="M4 11V7a4 4 0 0 1 8 0v4l1 1.5H3L4 11ZM6.5 14h3"/></svg>,
  moon: <svg viewBox="0 0 16 16" {...s}><path d="M13.5 9.5A5.5 5.5 0 0 1 6.5 2.5a5.5 5.5 0 1 0 7 7Z"/></svg>,
  gauge: <svg viewBox="0 0 16 16" {...s}><path d="M2.5 11a5.5 5.5 0 1 1 11 0M8 11l3-4"/></svg>,
  check: <svg viewBox="0 0 16 16" {...s}><rect x="1.5" y="1.5" width="13" height="13" rx="3"/><path d="m5 8.2 2 2 4-4.4"/></svg>,
};

export const CopyButton = ({ text, label, done, className = 'copy', tip }: { text: string; label: string; done?: string; className?: string; tip?: boolean }) => (
  <button type="button" className={className} data-copy={text} data-label={label} data-done={done ?? label} aria-label={label}>
    <Copy />
    <Check />
    {tip ? <span className="tip">{label}</span> : null}
  </button>
);
