import { NativeEventEmitter, NativeModules } from 'react-native';
import RnVoicekit from './NativeRnVoicekit';

const emitter = new NativeEventEmitter(NativeModules.RnVoicekit);

export type SpeechErrorEvent = { code: string; message: string };
export type SpeechResultsEvent = { value: string[] };

export function subscribe(handlers: {
  onSpeechStart?: () => void;
  onSpeechEnd?: () => void;
  onSpeechError?: (e: SpeechErrorEvent) => void;
  onSpeechResults?: (v: string[]) => void;
  onSpeechPartialResults?: (v: string[]) => void;
}) {
  const subs = [
    emitter.addListener('onSpeechStart', handlers.onSpeechStart || (() => {})),
    emitter.addListener('onSpeechEnd', handlers.onSpeechEnd || (() => {})),
    emitter.addListener('onSpeechError', (e: any) =>
      handlers.onSpeechError?.(e as SpeechErrorEvent),
    ),
    emitter.addListener('onSpeechResults', (e: any) =>
      handlers.onSpeechResults?.((e as SpeechResultsEvent).value),
    ),
    emitter.addListener('onSpeechPartialResults', (e: any) =>
      handlers.onSpeechPartialResults?.((e as SpeechResultsEvent).value),
    ),
  ];
  return () => subs.forEach((s) => s.remove());
}

export async function start(locale = 'en-US') {
  return RnVoicekit.start({ locale, partialResults: true });
}

export async function stop() {
  return RnVoicekit.stop();
}

export async function cancel() {
  return RnVoicekit.cancel();
}

export async function isAvailable() {
  return RnVoicekit.isAvailable();
}
