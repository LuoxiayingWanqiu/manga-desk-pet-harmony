import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  ChatTurn,
  PetConfig,
  PetMemory,
  PetMessage,
  ReminderState,
  createDefaultConfig,
  createDefaultReminderState
} from '../model/PetModels';

const PREF_NAME: string = 'manga_desk_pet';
const KEY_CONFIG: string = 'config';
const KEY_MESSAGES: string = 'messages';
const KEY_MEMORIES: string = 'memories';
const KEY_TOTAL: string = 'msg_total';
const KEY_REMIND: string = 'remind_state';

const MESSAGE_CAP: number = 120;
const MEMORY_CAP: number = 60;

function emptyNumberMap(): Record<string, number> {
  const map: Record<string, number> = {};
  return map;
}

export class PetStore {
  private prefs: preferences.Preferences | undefined = undefined;
  private config: PetConfig = createDefaultConfig();
  private messages: PetMessage[] = [];
  private memories: PetMemory[] = [];
  private reminder: ReminderState = createDefaultReminderState();
  private msgTotal: number = 0;

  async init(context: common.Context): Promise<void> {
    this.prefs = await preferences.getPreferences(context, PREF_NAME);
    if (this.prefs === undefined) {
      return;
    }
    const configRaw = await this.prefs.get(KEY_CONFIG, '');
    if (typeof configRaw === 'string' && configRaw.length > 0) {
      this.loadConfig(configRaw);
    }
    const messagesRaw = await this.prefs.get(KEY_MESSAGES, '');
    if (typeof messagesRaw === 'string' && messagesRaw.length > 0) {
      this.loadMessages(messagesRaw);
    }
    const memoriesRaw = await this.prefs.get(KEY_MEMORIES, '');
    if (typeof memoriesRaw === 'string' && memoriesRaw.length > 0) {
      this.loadMemories(memoriesRaw);
    }
    const totalRaw = await this.prefs.get(KEY_TOTAL, 0);
    if (typeof totalRaw === 'number') {
      this.msgTotal = totalRaw;
    } else if (typeof totalRaw === 'string' && totalRaw.length > 0) {
      const parsed = parseInt(totalRaw);
      this.msgTotal = Number.isFinite(parsed) ? parsed : 0;
    }
    const remindRaw = await this.prefs.get(KEY_REMIND, '');
    if (typeof remindRaw === 'string' && remindRaw.length > 0) {
      this.loadReminder(remindRaw);
    }
  }

  private loadConfig(raw: string): void {
    const base = createDefaultConfig();
    try {
      const parsed = JSON.parse(raw) as PetConfig;
      const cfg: PetConfig = {
        provider: typeof parsed.provider === 'string' ? parsed.provider : base.provider,
        baseUrl: typeof parsed.baseUrl === 'string' ? parsed.baseUrl : base.baseUrl,
        model: typeof parsed.model === 'string' ? parsed.model : base.model,
        apiKey: typeof parsed.apiKey === 'string' ? parsed.apiKey : base.apiKey,
        temperature: typeof parsed.temperature === 'number' ? parsed.temperature : base.temperature,
        maxTokens: typeof parsed.maxTokens === 'number' ? parsed.maxTokens : base.maxTokens,
        persona: typeof parsed.persona === 'string' && parsed.persona.length > 0 ?
          parsed.persona : base.persona,
        nameUser: typeof parsed.nameUser === 'string' && parsed.nameUser.length > 0 ?
          parsed.nameUser : base.nameUser,
        nameChar: typeof parsed.nameChar === 'string' && parsed.nameChar.length > 0 ?
          parsed.nameChar : base.nameChar,
        remindOn: typeof parsed.remindOn === 'boolean' ? parsed.remindOn : base.remindOn
      };
      this.config = cfg;
    } catch (error) {
      this.config = base;
    }
  }

  private loadMessages(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as PetMessage[];
      if (!Array.isArray(parsed)) {
        return;
      }
      const out: PetMessage[] = [];
      for (let i = 0; i < parsed.length; i++) {
        const item = parsed[i];
        const msg: PetMessage = {
          role: typeof item.role === 'string' ? item.role : 'user',
          text: typeof item.text === 'string' ? item.text : '',
          emotion: typeof item.emotion === 'string' ? item.emotion : '',
          ts: typeof item.ts === 'number' ? item.ts : 0
        };
        out.push(msg);
      }
      this.messages = out;
    } catch (error) {
      this.messages = [];
    }
  }

  private loadMemories(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as PetMemory[];
      if (!Array.isArray(parsed)) {
        return;
      }
      const out: PetMemory[] = [];
      for (let i = 0; i < parsed.length; i++) {
        const item = parsed[i];
        const mem: PetMemory = {
          text: typeof item.text === 'string' ? item.text : '',
          tags: typeof item.tags === 'string' ? item.tags : '',
          ts: typeof item.ts === 'number' ? item.ts : 0
        };
        if (mem.text.length > 0) {
          out.push(mem);
        }
      }
      this.memories = out;
    } catch (error) {
      this.memories = [];
    }
  }

  private loadReminder(raw: string): void {
    const base = createDefaultReminderState();
    try {
      const parsed = JSON.parse(raw) as ReminderState;
      base.day = typeof parsed.day === 'string' ? parsed.day : '';
      base.last = parsed.last ?? emptyNumberMap();
      base.count = parsed.count ?? emptyNumberMap();
      base.ignored = parsed.ignored ?? emptyNumberMap();
      base.total = typeof parsed.total === 'number' ? parsed.total : 0;
      base.pendingKey = typeof parsed.pendingKey === 'string' ? parsed.pendingKey : '';
      base.pendingTs = typeof parsed.pendingTs === 'number' ? parsed.pendingTs : 0;
      base.pendingText = typeof parsed.pendingText === 'string' ? parsed.pendingText : '';
      this.reminder = base;
    } catch (error) {
      this.reminder = base;
    }
  }

  private async persist(key: string, value: string): Promise<void> {
    if (this.prefs === undefined) {
      return;
    }
    await this.prefs.put(key, value);
    await this.prefs.flush();
  }

  private async persistTotal(): Promise<void> {
    if (this.prefs === undefined) {
      return;
    }
    await this.prefs.put(KEY_TOTAL, this.msgTotal);
    await this.prefs.flush();
  }

  getConfig(): PetConfig {
    return this.config;
  }

  updateConfig(cfg: PetConfig): void {
    this.config = cfg;
    this.persist(KEY_CONFIG, JSON.stringify(cfg));
  }

  getMsgTotal(): number {
    return this.msgTotal;
  }

  getMemoryCount(): number {
    return this.memories.length;
  }

  getMemories(): PetMemory[] {
    return this.memories.slice();
  }

  latestMemory(): string {
    if (this.memories.length === 0) {
      return '';
    }
    return this.memories[0].text;
  }

  memoryDigest(limit: number): string {
    const parts: string[] = [];
    const count = Math.min(limit, this.memories.length);
    for (let i = 0; i < count; i++) {
      parts.push(this.memories[i].text);
    }
    return parts.join('；');
  }

  recentTurns(limit: number): ChatTurn[] {
    const out: ChatTurn[] = [];
    const start = Math.max(0, this.messages.length - limit);
    for (let i = start; i < this.messages.length; i++) {
      const item = this.messages[i];
      const turn: ChatTurn = {
        role: item.role,
        content: item.text
      };
      out.push(turn);
    }
    return out;
  }

  addMessage(role: string, text: string, emotion: string): void {
    const msg: PetMessage = {
      role: role,
      text: text,
      emotion: emotion,
      ts: Date.now()
    };
    this.messages.push(msg);
    if (this.messages.length > MESSAGE_CAP) {
      this.messages.shift();
    }
    this.msgTotal += 1;
    this.persist(KEY_MESSAGES, JSON.stringify(this.messages));
    this.persistTotal();
  }

  addMemory(text: string, tags: string): void {
    const value = text.trim();
    if (value.length === 0) {
      return;
    }
    for (let i = 0; i < this.memories.length; i++) {
      if (this.memories[i].text === value) {
        return;
      }
    }
    const mem: PetMemory = {
      text: value,
      tags: tags,
      ts: Date.now()
    };
    this.memories.unshift(mem);
    if (this.memories.length > MEMORY_CAP) {
      this.memories.pop();
    }
    this.persist(KEY_MEMORIES, JSON.stringify(this.memories));
  }

  clear(): void {
    this.messages = [];
    this.memories = [];
    this.msgTotal = 0;
    this.persist(KEY_MESSAGES, '[]');
    this.persist(KEY_MEMORIES, '[]');
    this.persistTotal();
  }

  getReminderState(): ReminderState {
    return this.reminder;
  }

  persistReminder(): void {
    this.persist(KEY_REMIND, JSON.stringify(this.reminder));
  }
}
