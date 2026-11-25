import { http } from '@kit.NetworkKit';
import { ChatTurn, PetConfig } from '../model/PetModels';

interface AiMessageDto {
  role: string;
  content: string;
}

interface ChatRequestBody {
  model: string;
  messages: AiMessageDto[];
  temperature: number;
  max_tokens: number;
  stream: boolean;
}

interface ChatResponseMessage {
  content?: string;
}

interface ChatResponseChoice {
  message?: ChatResponseMessage;
}

interface ChatResponse {
  choices?: ChatResponseChoice[];
}

function completionsUrl(baseUrl: string): string {
  let base = baseUrl.trim();
  while (base.endsWith('/')) {
    base = base.substring(0, base.length - 1);
  }
  if (base.endsWith('/chat/completions')) {
    return base;
  }
  return base + '/chat/completions';
}

function buildBody(config: PetConfig, turns: ChatTurn[], digest: string): ChatRequestBody {
  const messages: AiMessageDto[] = [];
  let persona = config.persona;
  if (digest.length > 0) {
    persona = persona + '\n你记得这些事：' + digest;
  }
  const systemMessage: AiMessageDto = {
    role: 'system',
    content: persona
  };
  messages.push(systemMessage);
  for (let i = 0; i < turns.length; i++) {
    const turn = turns[i];
    const item: AiMessageDto = {
      role: turn.role,
      content: turn.content
    };
    messages.push(item);
  }
  const temperature = Number.isFinite(config.temperature) && config.temperature > 0 ?
    config.temperature : 0.85;
  const maxTokens = Number.isFinite(config.maxTokens) && config.maxTokens > 0 ?
    config.maxTokens : 220;
  const body: ChatRequestBody = {
    model: config.model,
    messages: messages,
    temperature: temperature,
    max_tokens: maxTokens,
    stream: false
  };
  return body;
}

export class AiService {
  static async ask(config: PetConfig, turns: ChatTurn[], digest: string): Promise<string> {
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ' + config.apiKey.trim()
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: JSON.stringify(buildBody(config, turns, digest)),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 60000
      };
      const response = await request.request(completionsUrl(config.baseUrl), options);
      if (response.responseCode !== http.ResponseCode.OK) {
        throw new Error('HTTP ' + response.responseCode.toString());
      }
      let text: string = '';
      if (typeof response.result === 'string') {
        text = response.result;
      } else {
        text = JSON.stringify(response.result);
      }
      const parsed = JSON.parse(text) as ChatResponse;
      const choices = parsed.choices ?? [];
      if (choices.length === 0) {
        throw new Error('模型没有回答');
      }
      const message = choices[0].message;
      const content = message?.content ?? '';
      const answer = content.trim();
      if (answer.length === 0) {
        throw new Error('模型没有回答');
      }
      return answer;
    } finally {
      request.destroy();
    }
  }
}
