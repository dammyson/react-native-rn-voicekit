import { TurboModuleRegistry, type TurboModule } from 'react-native';

export interface Spec extends TurboModule {
  isAvailable(): Promise<boolean>;
  start(options?: { locale?: string; partialResults?: boolean }): Promise<void>;
  stop(): Promise<void>;
  cancel(): Promise<void>;
}

export default TurboModuleRegistry.getEnforcing<Spec>('RnVoicekit');
