import { VoiceBeam } from 'voice-glow';
// The prompt glows as if Claude were listening: a level that breathes, with no microphone.
const level = () => 0.25 + 0.2 * Math.sin(performance.now() / 420) + 0.12 * Math.sin(performance.now() / 170);
export default (el: HTMLElement) => {
  const html = el.innerHTML;
  return (
    <VoiceBeam type="pill" theme={document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light'} level={level as any}>
      <div dangerouslySetInnerHTML={{ __html: html }} />
    </VoiceBeam>
  );
};
