export interface PetConfig {
  provider: string;
  baseUrl: string;
  model: string;
  apiKey: string;
  temperature: number;
  maxTokens: number;
  persona: string;
  nameUser: string;
  nameChar: string;
  remindOn: boolean;
}

export interface PetMessage {
  role: string;
  text: string;
  emotion: string;
  ts: number;
  inner?: string;
  // 这一话的标题，由模型生成，只挂在角色回复上
  title?: string;
  // 模型原始输出（含表情、选项标签），只用于回灌对话历史，界面上不显示
  raw?: string;
}

// 一轮完整对话：玩家说的、角色回的、当时选的表情图、当时那句内心。
export interface ChatRound {
  yourText: string;
  reply: string;
  emotion: string;
  inner: string;
  title: string;
  ts: number;
}

export interface PetMemory {
  text: string;
  tags: string;
  ts: number;
}

export interface ChatTurn {
  role: string;
  content: string;
}

export interface ProviderPreset {
  key: string;
  label: string;
  baseUrl: string;
  model: string;
}

export interface ReminderState {
  day: string;
  last: Record<string, number>;
  count: Record<string, number>;
  ignored: Record<string, number>;
  total: number;
  pendingKey: string;
  pendingTs: number;
  pendingText: string;
}

export interface ReminderHit {
  key: string;
  text: string;
}

export interface ReminderPollResult {
  hit: ReminderHit | undefined;
  changed: boolean;
}

export const PET_PERSONA: string =
  '你叫高松灯，是住在用户手机里的一页漫画里的女孩。' +
  '说话短、口语化、有一点自己的脾气，不超过两句话。' +
  '你记得你们之前聊过的事，会自然地带出来，但不要复述记忆清单。' +
  '你关心用户，但不劝、不诊断、不说教。';

export function createDefaultConfig(): PetConfig {
  const cfg: PetConfig = {
    provider: 'deepseek',
    baseUrl: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat',
    apiKey: '',
    temperature: 0.85,
    maxTokens: 360,
    persona: PET_PERSONA,
    nameUser: '你',
    nameChar: '高松灯',
    remindOn: true
  };
  return cfg;
}

export function createDefaultReminderState(): ReminderState {
  const last: Record<string, number> = {};
  const count: Record<string, number> = {};
  const ignored: Record<string, number> = {};
  const state: ReminderState = {
    day: '',
    last: last,
    count: count,
    ignored: ignored,
    total: 0,
    pendingKey: '',
    pendingTs: 0,
    pendingText: ''
  };
  return state;
}

export const PET_PROVIDERS: ProviderPreset[] = [
  {
    key: 'deepseek',
    label: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat'
  },
  {
    key: 'qwen',
    label: '通义千问',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    model: 'qwen-plus'
  },
  {
    key: 'kimi',
    label: 'Kimi',
    baseUrl: 'https://api.moonshot.cn/v1',
    model: 'moonshot-v1-8k'
  },
  {
    key: 'glm',
    label: '智谱 GLM',
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    model: 'glm-4-flash'
  },
  {
    key: 'openrouter',
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    model: 'openai/gpt-4o-mini'
  },
  {
    key: 'ollama',
    label: '本地 Ollama',
    baseUrl: 'http://127.0.0.1:11434/v1',
    model: 'qwen2.5:7b'
  }
];

export const PET_HEADER_HEIGHT: number = 38;
export const PET_WEIGHT_YOU: number = 160;
export const PET_WEIGHT_HER: number = 464;
export const PET_WEIGHT_NOTE: number = 154;

export const PET_PAPER: string = '#FAF7FA';
export const PET_SURFACE: string = '#FCF9FB';
export const PET_INK: string = '#1A161C';
export const PET_INK_SOFT: string = '#5C545E';
export const PET_GRAY: string = '#928A9C';
export const PET_PINK: string = '#F7A8C8';
export const PET_PINK_DEEP: string = '#D61E7A';
export const PET_YOU_BG: string = '#FCEBF3';
export const PET_NOTE_BG: string = '#FAF8FA';
export const PET_HALFTONE: string = '#D8D0DC';
export const PET_LINE_SOFT: string = '#E4DEE6';
