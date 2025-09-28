import { useEffect, useState } from 'react';
import {
  SafeAreaView,
  StyleSheet,
  Text,
  Button,
  PermissionsAndroid,
  Platform,
  ScrollView,
  NativeEventEmitter,
  NativeModules,
} from 'react-native';

const { RnVoicekit } = NativeModules;
const voicekitEmitter = new NativeEventEmitter(RnVoicekit);

type SpeechErrorEvent = { code: string; message: string };
type SpeechResultsEvent = { value: string[] };

async function requestMicPermission(): Promise<boolean> {
  if (Platform.OS === 'android') {
    const granted = await PermissionsAndroid.request(
      PermissionsAndroid.PERMISSIONS.RECORD_AUDIO,
      {
        title: 'Microphone Permission',
        message: 'This app needs access to your microphone for speech recognition.',
        buttonNeutral: 'Ask Me Later',
        buttonNegative: 'Cancel',
        buttonPositive: 'OK',
      }
    );
    return granted === PermissionsAndroid.RESULTS.GRANTED;
  }
  return true; // iOS handles via Info.plist
}

const App = () => {
  const [logs, setLogs] = useState<string[]>([]);

  const addLog = (msg: string) => {
    console.log(msg);
    setLogs((prev) => [msg, ...prev]);
  };

  useEffect(() => {
    const subs = [
      voicekitEmitter.addListener('onSpeechStart', () =>
        addLog('🎤 Speech started')
      ),
      voicekitEmitter.addListener('onSpeechEnd', () =>
        addLog('🛑 Speech ended')
      ),
      voicekitEmitter.addListener('onSpeechError', (e: any) => {
        const err = e as SpeechErrorEvent;
        addLog(`❌ Error: ${err.code} - ${err.message}`);
      }),
      voicekitEmitter.addListener('onSpeechResults', (e: any) => {
        const res = e as SpeechResultsEvent;
        addLog(`✅ Final: ${JSON.stringify(res.value)}`);
      }),
      voicekitEmitter.addListener('onSpeechPartialResults', (e: any) => {
        const res = e as SpeechResultsEvent;
        addLog(`⌛ Partial: ${JSON.stringify(res.value)}`);
      }),
    ];

    return () => subs.forEach((s) => s.remove());
  }, []);

  const start = async () => {
    const ok = await requestMicPermission();
    if (!ok) {
      addLog('🚫 Mic permission denied');
      return;
    }
    try {
      await RnVoicekit.start({ locale: 'en-US', partialResults: true });
      addLog('▶️ Started listening...');
    } catch (err) {
      addLog(`❌ Start error: ${JSON.stringify(err)}`);
    }
  };

  const stop = async () => {
    try {
      await RnVoicekit.stop();
      addLog('⏹️ Stopped listening');
    } catch (err) {
      addLog(`❌ Stop error: ${JSON.stringify(err)}`);
    }
  };

  const cancel = async () => {
    try {
      await RnVoicekit.cancel();
      addLog('❌ Cancelled listening');
    } catch (err) {
      addLog(`❌ Cancel error: ${JSON.stringify(err)}`);
    }
  };

  return (
    <SafeAreaView style={styles.container}>
      <Text style={styles.title}>🎙️ RnVoicekit Example</Text>
      <Button title="Start" onPress={start} />
      <Button title="Stop" onPress={stop} />
      <Button title="Cancel" onPress={cancel} />

      <ScrollView style={styles.logs}>
        {logs.map((l, idx) => (
          <Text key={idx} style={styles.logLine}>
            {l}
          </Text>
        ))}
      </ScrollView>
    </SafeAreaView>
  );
};

const styles = StyleSheet.create({
  container: { flex: 1, padding: 16, backgroundColor: '#fff' },
  title: { fontSize: 20, fontWeight: '600', marginBottom: 16 },
  logs: { marginTop: 16 },
  logLine: { fontSize: 14, marginBottom: 8 },
});

export default App;
