import { VoiceRing } from 'voice-ring';
const level = () => 0.35 + 0.25 * Math.sin(performance.now() / 380) * Math.sin(performance.now() / 910);
export default () => <VoiceRing size={220} state="speaking" level={level} {...({ hoverBend: true, theme: 'auto' } as any)} />;
