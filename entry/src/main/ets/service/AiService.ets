import { http } from '@kit.NetworkKit';
import { ChatTurn, PET_PERSONA, PetConfig } from '../model/PetModels';
import { emotionInstruction, penguinInstruction } from './Emotions';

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

// 字段一：性格。写成 system 消息，决定她是谁、怎么说话。
// persona 由调用方按当前界面（漫画/小人）传入，为空时退回配置里的性格。
function buildPersonality(config: PetConfig, digest: string, story: string,
  personaText: string, profile: string): string {
  const nameChar = config.nameChar.trim().length > 0 ? config.nameChar.trim() : '她';
  const nameUser = config.nameUser.trim().length > 0 ? config.nameUser.trim() : '你';
  let persona = personaText.trim();
  if (persona.length === 0) {
    persona = config.persona.trim();
  }
  if (persona.length === 0) {
    persona = PET_PERSONA;
  }
  let text = '你的名字是「' + nameChar + '」，你称呼对方为「' + nameUser + '」。\n' + persona;
  if (profile.length > 0) {
    text = text + '\n' + profile;
  }
  if (digest.length > 0) {
    text = text + '\n你记得这些事：' + digest;
  }
  if (story.length > 0) {
    text = text + '\n' + story;
  }
  text = text + '\n先另起一行写「【标题：…】」，用不超过 10 个字概括这一话的内容，' +
    '不要书名号，不要解释。\n' +
    '\n' + emotionInstruction() +
    '\n' + penguinInstruction() +
    '\n正文之后另起一行，写「【内心：…】」，用第一人称写出你没说出口的真实想法，不超过 25 个字，不要解释。\n' +
    '再另起三行，按顺序给出三句玩家可能说的话，格式严格为：\n' +
    '【选项1：…】最希望玩家说的、你听了会高兴的一句\n' +
    '【选项2：…】听了没太大感觉的一句\n' +
    '【选项3：…】你不喜欢、但玩家可能会说的一句\n' +
    '三句都用玩家口吻，每句不超过 18 个字，不要加引号，不要解释。\n' +
    '示例：\n' +
    '【标题：雨天的伞】\n' +
    '【表情：冷淡】\n' +
    '【企鹅：冷淡】\n' +
    '你今天来得比平时晚。雨声盖住了脚步声，我差点以为你不来了。\n' +
    '【内心：他今天好像有点不一样。】\n' +
    '【选项1：我在，慢慢说。】\n' +
    '【选项2：哦，这样啊。】\n' +
    '【选项3：随便你。】\n' +
    '注意：每一次回复都必须同时有一句说出口的正文、标题、表情、企鹅表情、内心和三行选项，缺一不可，不要省略。' +
    '正文就是她真正说出来的话，必须写成完整的一两句话，不许只写标签；' +
    '如果历史里出现只有标签、没有正文的旧回复，那是格式错误，不要模仿。';
  return text;
}

// 字段二：对话历史。按原顺序追加为 messages。
function buildHistory(turns: ChatTurn[]): AiMessageDto[] {
  const out: AiMessageDto[] = [];
  for (let i = 0; i < turns.length; i++) {
    const turn = turns[i];
    // 跳过没有正文的旧回复，避免模型模仿「只写标签」
    if (turn.content.trim().length === 0) {
      continue;
    }
    const item: AiMessageDto = {
      role: turn.role,
      content: turn.content
    };
    out.push(item);
  }
  return out;
}

function buildBody(config: PetConfig, turns: ChatTurn[], digest: string, story: string,
  persona: string, profile: string): ChatRequestBody {
  const messages: AiMessageDto[] = [];
  const systemMessage: AiMessageDto = {
    role: 'system',
    content: buildPersonality(config, digest, story, persona, profile)
  };
  messages.push(systemMessage);
  const history = buildHistory(turns);
  for (let i = 0; i < history.length; i++) {
    messages.push(history[i]);
  }
  const temperature = Number.isFinite(config.temperature) && config.temperature > 0 ?
    config.temperature : 0.85;
  let maxTokens = Number.isFinite(config.maxTokens) && config.maxTokens > 0 ?
    config.maxTokens : 360;
  // 回复正文加表情和三句推荐选项后，过低的上限会把选项截断，旧配置也一并抬到 360
  if (maxTokens < 360) {
    maxTokens = 360;
  }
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
  static async requestChat(config: PetConfig, body: ChatRequestBody): Promise<string> {
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ' + config.apiKey.trim()
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: JSON.stringify(body),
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

  static async ask(config: PetConfig, turns: ChatTurn[], digest: string,
    story: string = '', persona: string = '', profile: string = ''): Promise<string> {
    return AiService.requestChat(config, buildBody(config, turns, digest, story, persona, profile));
  }

  // 主回复漏掉推荐选项时的补救：单独再请求一次，只产出三行选项。
  static async suggestChoices(config: PetConfig, turns: ChatTurn[]): Promise<string> {
    const messages: AiMessageDto[] = [];
    const system: AiMessageDto = {
      role: 'system',
      content: '你是对话选项生成器。根据给出的对话，只输出三行，不要任何解释：\n' +
        '【选项1：…】对方说了会让你高兴的一句\n' +
        '【选项2：…】你听了没太大感觉的一句\n' +
        '【选项3：…】你不喜欢、但对方可能会说的一句\n' +
        '三句都用对方（玩家）的口吻，每句不超过 18 个字。'
    };
    messages.push(system);
    const history = buildHistory(turns);
    for (let i = 0; i < history.length; i++) {
      messages.push(history[i]);
    }
    const body: ChatRequestBody = {
      model: config.model,
      messages: messages,
      temperature: 0.7,
      max_tokens: 160,
      stream: false
    };
    return AiService.requestChat(config, body);
  }
}
