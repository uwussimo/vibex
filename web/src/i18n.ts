import en from './i18n/en.json';
import ru from './i18n/ru.json';
import uz from './i18n/uz.json';
import es from './i18n/es.json';
import zh from './i18n/zh.json';

export type Lang = 'en' | 'ru' | 'uz' | 'es' | 'zh';
export const LANGS: Record<Lang, { html: string; path: string; label: string; name: string; locale: string }> = {
  en: { html: 'en', path: '/', label: 'EN', name: 'English', locale: 'en_US' },
  ru: { html: 'ru', path: '/ru/', label: 'RU', name: 'Русский', locale: 'ru_RU' },
  uz: { html: 'uz', path: '/uz/', label: 'UZ', name: 'Oʻzbekcha', locale: 'uz_UZ' },
  es: { html: 'es', path: '/es/', label: 'ES', name: 'Español', locale: 'es_ES' },
  zh: { html: 'zh-Hans', path: '/zh/', label: '中文', name: '简体中文', locale: 'zh_CN' },
};
const tables: Record<Lang, Record<string, string>> = { en, ru, uz, es, zh };

/** The string for a key in a language, falling back to English; the build fails on a key English lacks. */
export function translator(lang: Lang) {
  const t = (key: string): string => {
    const value = tables[lang][key] ?? (en as Record<string, string>)[key];
    if (value === undefined) throw new Error(`Missing string: ${key}`);
    return value;
  };
  /** For strings that carry markup such as <code> or <br>. */
  const html = (key: string) => ({ dangerouslySetInnerHTML: { __html: t(key) } });
  /** Plain text with the markup stripped, for attributes and island props. */
  const plain = (key: string) => t(key).replace(/<br\s*\/?>/g, ' ').replace(/<[^>]+>/g, '');
  return { t, html, plain, lang };
}
export type T = ReturnType<typeof translator>;

/** Fails the build when a language has a key English doesn't, or misses one English has. */
export function checkStrings() {
  const base = Object.keys(en);
  for (const [lang, table] of Object.entries(tables)) {
    const missing = base.filter((k) => !(k in table));
    const stale = Object.keys(table).filter((k) => !(k in en));
    if (missing.length || stale.length) throw new Error(`${lang}: missing ${missing.join(', ') || '-'}; stale ${stale.join(', ') || '-'}`);
  }
}
