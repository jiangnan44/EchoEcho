import { OfflineTts, OfflineTtsConfig, TtsInput } from 'sherpa_onnx';
import { speechPcm } from './CoriAudio';

export function createCori(root: string): OfflineTts {
  const config = new OfflineTtsConfig();
  config.model.numThreads = 3;
  config.model.vits.model = root + '/en_GB-cori-medium.onnx';
  config.model.vits.tokens = root + '/tokens.txt';
  // The model's 'en' selects Great Britain. Keep eSpeak's pronunciation rules active
  // for words outside the dictionary, including inflections, names and abbreviations.
  config.model.vits.dataDir = root + '/espeak-ng-data';
  return new OfflineTts(config);
}

// Run this only on the synthesis worker or in the isolated device test.
export function synthesize(engine: OfflineTts, text: string): Int16Array {
  const input = new TtsInput();
  input.text = text;
  input.enableExternalBuffer = false;
  const output = engine.generate(input);
  return speechPcm(output.samples, output.sampleRate);
}
