import { useEffect, useState } from 'react';
import { MetalText } from 'metal-fx';

const siteTheme = () => (document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light');

// Liquid metal inside the glyphs, at the size and weight the server's text already has. It follows the
// site's light or dark switch, not the system's, since the two can differ.
function Metal({ el, text }: { el: HTMLElement; text: string }) {
  const [theme, setTheme] = useState(siteTheme);
  const [font, setFont] = useState('');
  const [color, setColor] = useState('');
  useEffect(() => {
    const read = () => {
      const s = getComputedStyle(el);
      setFont(`${s.fontWeight} ${s.fontSize}/${s.lineHeight} Inter, 'PingFang SC', 'Hiragino Sans GB', sans-serif`);
      setColor(s.color.startsWith('rgb') ? toHex(s.color) : s.color);
      setTheme(siteTheme());
    };
    read();
    const mo = new MutationObserver(read);
    mo.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
    const mq = matchMedia('(max-width: 720px)');
    mq.addEventListener('change', read);
    return () => { mo.disconnect(); mq.removeEventListener('change', read); };
  }, [el]);
  if (!font) return <>{text}</>;
  return <MetalText key={`${theme}${font}`} font={font} color={color} theme={theme}>{text}</MetalText>;
}

function toHex(rgb: string) {
  const [r, g, b] = rgb.match(/\d+/g)!.map(Number);
  return `#${[r, g, b].map((v) => v.toString(16).padStart(2, '0')).join('')}`;
}

export default (el: HTMLElement, props: { text: string }) => <Metal el={el} text={props.text} />;
