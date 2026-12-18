import { MessageEvents, worker } from '@kit.ArkTS';
import { OfflineTts } from 'sherpa_onnx';
import { createCori, synthesize } from '../playback/CoriEngine';
import { SpeechJob } from '../playback/CoriAudio';

const port = worker.workerPort;
let engine: OfflineTts | undefined;

port.onmessage = (event: MessageEvents): void => {
  try {
    const job = event.data as SpeechJob;
    if (!engine) {
      engine = createCori(job.root);
    }
    const bytes = synthesize(engine, job.text).buffer as ArrayBuffer;
    port.postMessage(bytes, [bytes]);
  } catch {
    port.postMessage(new ArrayBuffer(0));
  }
};
