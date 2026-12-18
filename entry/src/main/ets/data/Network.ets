import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';

export class SourceBusy extends Error {
  constructor() {
    super('来源繁忙，请稍后重试。');
  }
}

export class Network {
  private current?: http.HttpRequest;

  cancel(): void {
    const active = this.current;
    this.current = undefined;
    active?.destroy();
  }

  async get(url: string, wordLookup: boolean = false): Promise<string> {
    const response = await this.fetch(url, false, wordLookup);
    if (typeof response.result !== 'string') {
      throw new Error('来源内容格式错误。');
    }
    return response.result as string;
  }

  async audio(url: string): Promise<ArrayBuffer> {
    const response = await this.fetch(url, true);
    if (!(response.result instanceof ArrayBuffer)) {
      throw new Error('未获取到音频数据');
    }
    return response.result as ArrayBuffer;
  }

  private async fetch(url: string, audio: boolean, wordLookup: boolean = false): Promise<http.HttpResponse> {
    this.cancel();
    const task = http.createHttp();
    this.current = task;
    let response: http.HttpResponse;
    try {
      response = await task.request(url, {
        method: http.RequestMethod.GET,
        header: { 'User-Agent': 'EchoEcho/0.1 (HarmonyOS; com.v.echoecho; personal development)' },
        expectDataType: audio ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.STRING,
        maxRedirects: audio || wordLookup ? 0 : 5,
        usingCache: false,
        connectTimeout: wordLookup ? 3000 : 6500,
        readTimeout: wordLookup ? 4000 : 12000,
        maxLimit: (audio ? 12 : 2) * 1024 * 1024
      });
    } catch (err) {
      throw new Error('暂时连不上这个来源，请检查网络或切换来源。(' + (err as BusinessError).code + ')');
    } finally {
      if (this.current === task) {
        this.cancel();
      }
    }
    if (response.responseCode === 429 || response.responseCode === 503) {
      throw new SourceBusy();
    }
    if (response.responseCode !== 200) {
      throw new Error('来源请求失败 (HTTP ' + response.responseCode + ')');
    }
    return response;
  }
}
