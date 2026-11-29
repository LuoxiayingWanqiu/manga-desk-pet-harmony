import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  ChatTurn,
  ChatRound,
  MeInfo,
  PET_PENGUIN_PERSONA,
  PET_PERSONA,
  PetConfig,
  PetMemory,
  PetMessage,
  createDefaultConfig
} from '../model/PetModels';
import { KeyStore } from './KeyStore';
import { penguinLabelFromKey } from './Emotions';

const PREF_NAME: string = 'manga_desk_pet';
const KEY_CONFIG: string = 'config';
const KEY_MESSAGES: string = 'messages';
const KEY_MEMORIES: string = 'memories';
const KEY_TOTAL: string = 'msg_total';
const KEY_PENGUIN: string = 'penguin';
const KEY_BOOKMARK: string = 'bookmark_round';
const KEY_BOOKMARKS: string = 'bookmark_slots';
const KEY_STORY: string = 'story_stage';
const KEY_PERSONAS: string = 'personas';
const KEY_PERSONA_PAPER: string = 'persona_paper';
const KEY_PERSONA_CHIBI: string = 'persona_chibi';
const KEY_PERSONA_VERSION: string = 'persona_ver';
const KEY_ME: string = 'me_info';
const KEY_CHOICES: string = 'last_choices';
export const BOOKMARK_SLOTS: number = 5;
// 性格槽位：先支持五个，漫画和小人各选一个
export const PERSONA_SLOTS: number = 5;

const MESSAGE_CAP: number = 120;
const MEMORY_CAP: number = 60;

export class PetStore {
  private prefs: preferences.Preferences | undefined = undefined;
  private config: PetConfig = createDefaultConfig();
  private messages: PetMessage[] = [];
  private memories: PetMemory[] = [];
  private penguin: string = 'cold';
  private bookmarks: number[] = [-1, -1, -1, -1, -1];
  // 第一格是漫画默认的高松灯，第二格是小人默认的凑企鹅
  private personas: string[] = [PET_PERSONA, PET_PENGUIN_PERSONA, '', '', ''];
  private personaPaper: number = 0;
  private personaChibi: number = 1;
  private storyStage: number = 0;
  // 只留最近一轮的三个选项，旧的在每次覆盖时自动丢掉
  private lastChoices: string[] = [];
  private meInfo: MeInfo = {
    nickname: '千早爱音',
    school: '羽丘女子学院',
    birthday: '9月8日'
  };
  private msgTotal: number = 0;
  private context: common.Context | undefined = undefined;

  async init(context: common.Context): Promise<void> {
    this.context = context;
    this.prefs = await preferences.getPreferences(context, PREF_NAME);
    if (this.prefs === undefined) {
      return;
    }
    const configRaw = await this.prefs.get(KEY_CONFIG, '');
    if (typeof configRaw === 'string' && configRaw.length > 0) {
      this.loadConfig(configRaw);
    }
    // apiKey 以文件为准；旧版本存在配置 JSON 里的 key 迁移到文件。
    if (!KeyStore.has(context) && this.config.apiKey.length > 0) {
      KeyStore.save(context, this.config.apiKey);
    }
    this.config.apiKey = KeyStore.load(context);
    // 性格最多五个槽位。第一格是漫画默认的高松灯，第二格是小人默认的凑企鹅；
    // 旧版本只有一条性格，迁移到第一格
    this.personas[0] = this.config.persona;
    const personasRaw = await this.prefs.get(KEY_PERSONAS, '');
    const hasPersonas = typeof personasRaw === 'string' && personasRaw.length > 0;
    if (hasPersonas) {
      this.loadPersonas(personasRaw);
    }
    const paperRaw = await this.prefs.get(KEY_PERSONA_PAPER, 0);
    this.personaPaper = this.toPersonaIndex(typeof paperRaw === 'number' ? paperRaw :
      (typeof paperRaw === 'string' ? paperRaw : 0));
    const chibiRaw = await this.prefs.get(KEY_PERSONA_CHIBI, 0);
    this.personaChibi = this.toPersonaIndex(typeof chibiRaw === 'number' ? chibiRaw :
      (typeof chibiRaw === 'string' ? chibiRaw : 0));
    if (!hasPersonas) {
      // 全新安装：小人直接用第二格的凑企鹅
      this.personaChibi = 1;
      this.persist(KEY_PERSONAS, JSON.stringify(this.personas));
      this.persist(KEY_PERSONA_PAPER, this.personaPaper.toString());
      this.persist(KEY_PERSONA_CHIBI, this.personaChibi.toString());
    }
    let ver = 0;
    const verRaw = await this.prefs.get(KEY_PERSONA_VERSION, 0);
    if (typeof verRaw === 'number') {
      ver = verRaw;
    } else if (typeof verRaw === 'string' && verRaw.length > 0) {
      const parsed = parseInt(verRaw);
      ver = Number.isFinite(parsed) ? parsed : 0;
    }
    if (ver < 2) {
      // 内置默认性格换成新版高松灯：只升级还停在旧默认上的槽位，自己写过的保留
      let upgraded = false;
      for (let i = 0; i < PERSONA_SLOTS; i++) {
        if (this.personas[i].indexOf('住在用户手机里') >= 0) {
          this.personas[i] = PET_PERSONA;
          upgraded = true;
        }
      }
      if (upgraded) {
        this.persist(KEY_PERSONAS, JSON.stringify(this.personas));
      }
    }
    if (ver < 3 && this.personaPaper === 0 && this.personaChibi === 0 &&
      this.personas[1].trim().length === 0) {
      // 小人开始有自己的默认性格（凑企鹅）：原来两边共用一条的直接分开
      this.personas[1] = PET_PENGUIN_PERSONA;
      this.personaChibi = 1;
      this.persist(KEY_PERSONAS, JSON.stringify(this.personas));
      this.persist(KEY_PERSONA_CHIBI, '1');
    }
    this.persist(KEY_PERSONA_VERSION, '3');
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
    // 企鹅只留最近一张：读回来就是上一轮的样子
    const penguinRaw = await this.prefs.get(KEY_PENGUIN, '');
    if (typeof penguinRaw === 'string' && this.isPenguinKey(penguinRaw)) {
      this.penguin = penguinRaw;
    }
    // 两个书签都只记轮次下标，不存对话内容
    const slotsRaw = await this.prefs.get(KEY_BOOKMARKS, '');
    if (typeof slotsRaw === 'string' && slotsRaw.length > 0) {
      this.loadBookmarks(slotsRaw);
    } else {
      // 旧版本只有一个书签，迁移到书签 1
      const oldRaw = await this.prefs.get(KEY_BOOKMARK, -1);
      if (typeof oldRaw === 'number' && oldRaw >= 0) {
        this.bookmarks[0] = oldRaw;
        this.persist(KEY_BOOKMARKS, JSON.stringify(this.bookmarks));
      }
    }
    // 暗线只存推进到第几段
    const storyRaw = await this.prefs.get(KEY_STORY, 0);
    if (typeof storyRaw === 'number' && storyRaw >= 0) {
      this.storyStage = storyRaw;
    }
    const meRaw = await this.prefs.get(KEY_ME, '');
    if (typeof meRaw === 'string' && meRaw.length > 0) {
      this.loadMeInfo(meRaw);
    }
    const choicesRaw = await this.prefs.get(KEY_CHOICES, '');
    if (typeof choicesRaw === 'string' && choicesRaw.length > 0) {
      this.loadLastChoices(choicesRaw);
    }
  }

  // 卡片在后台直接聊了一轮后，应用回到前台时把磁盘上的最新状态读回来
  async reload(): Promise<void> {
    if (this.prefs === undefined) {
      return;
    }
    const messagesRaw = await this.prefs.get(KEY_MESSAGES, '');
    this.messages = [];
    if (typeof messagesRaw === 'string' && messagesRaw.length > 0) {
      this.loadMessages(messagesRaw);
    }
    const totalRaw = await this.prefs.get(KEY_TOTAL, 0);
    if (typeof totalRaw === 'number') {
      this.msgTotal = totalRaw;
    }
    const memoriesRaw = await this.prefs.get(KEY_MEMORIES, '');
    this.memories = [];
    if (typeof memoriesRaw === 'string' && memoriesRaw.length > 0) {
      this.loadMemories(memoriesRaw);
    }
    const penguinRaw = await this.prefs.get(KEY_PENGUIN, '');
    if (typeof penguinRaw === 'string' && this.isPenguinKey(penguinRaw)) {
      this.penguin = penguinRaw;
    }
    const storyRaw = await this.prefs.get(KEY_STORY, 0);
    if (typeof storyRaw === 'number' && storyRaw >= 0) {
      this.storyStage = storyRaw;
    }
    this.lastChoices = [];
    const choicesRaw = await this.prefs.get(KEY_CHOICES, '');
    if (typeof choicesRaw === 'string' && choicesRaw.length > 0) {
      this.loadLastChoices(choicesRaw);
    }
  }

  private loadLastChoices(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as string[];
      if (!Array.isArray(parsed)) {
        return;
      }
      this.lastChoices = [];
      for (let i = 0; i < parsed.length && i < 3; i++) {
        const value = parsed[i];
        if (typeof value === 'string' && value.length > 0) {
          this.lastChoices.push(value);
        }
      }
    } catch (error) {
    }
  }

  private loadMeInfo(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as MeInfo;
      const info: MeInfo = {
        nickname: typeof parsed.nickname === 'string' ? parsed.nickname : '千早爱音',
        school: typeof parsed.school === 'string' ? parsed.school : '羽丘女子学院',
        birthday: typeof parsed.birthday === 'string' ? parsed.birthday : '9月8日'
      };
      this.meInfo = info;
    } catch (error) {
    }
  }

  getMeInfo(): MeInfo {
    const info: MeInfo = {
      nickname: this.meInfo.nickname,
      school: this.meInfo.school,
      birthday: this.meInfo.birthday
    };
    return info;
  }

  setMeInfo(nickname: string, school: string, birthday: string): void {
    const info: MeInfo = {
      nickname: nickname,
      school: school,
      birthday: birthday
    };
    this.meInfo = info;
    this.persist(KEY_ME, JSON.stringify(info));
  }

  private loadBookmarks(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as number[];
      if (!Array.isArray(parsed)) {
        return;
      }
      for (let i = 0; i < BOOKMARK_SLOTS; i++) {
        const value = parsed[i];
        this.bookmarks[i] = typeof value === 'number' && value >= 0 ? value : -1;
      }
    } catch (error) {
    }
  }

  private loadPersonas(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as string[];
      if (!Array.isArray(parsed)) {
        return;
      }
      for (let i = 0; i < PERSONA_SLOTS; i++) {
        const value = parsed[i];
        this.personas[i] = typeof value === 'string' ? value : '';
      }
    } catch (error) {
    }
  }

  private toPersonaIndex(raw: string | number): number {
    let value = 0;
    if (typeof raw === 'number') {
      value = raw;
    } else if (typeof raw === 'string' && raw.length > 0) {
      const parsed = parseInt(raw);
      value = Number.isFinite(parsed) ? parsed : 0;
    }
    if (!Number.isFinite(value) || value < 0 || value >= PERSONA_SLOTS) {
      return 0;
    }
    return Math.floor(value);
  }

  private isPenguinKey(key: string): boolean {
    return key === 'happy' || key === 'like' || key === 'cute' ||
      key === 'shout' || key === 'cold' || key === 'sad';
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
        panicOn: typeof parsed.panicOn === 'boolean' ? parsed.panicOn : base.panicOn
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
          ts: typeof item.ts === 'number' ? item.ts : 0,
          inner: typeof item.inner === 'string' ? item.inner : '',
          title: typeof item.title === 'string' ? item.title : '',
          raw: typeof item.raw === 'string' ? item.raw : ''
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
    if (this.context !== undefined) {
      KeyStore.save(this.context, cfg.apiKey);
    }
    this.persist(KEY_CONFIG, JSON.stringify(this.copyWithoutKey(cfg)));
  }

  private copyWithoutKey(base: PetConfig): PetConfig {
    const cfg: PetConfig = {
      provider: base.provider,
      baseUrl: base.baseUrl,
      model: base.model,
      apiKey: '',
      temperature: base.temperature,
      maxTokens: base.maxTokens,
      persona: base.persona,
      nameUser: base.nameUser,
      nameChar: base.nameChar,
      panicOn: base.panicOn
    };
    return cfg;
  }

  getPersonas(): string[] {
    return this.personas.slice();
  }

  getPersonaPaper(): number {
    return this.personaPaper;
  }

  getPersonaChibi(): number {
    return this.personaChibi;
  }

  // 当前界面用哪一条性格：小人界面读小人那格，其余（漫画）读漫画那格
  personaFor(mode: string): string {
    const index = mode === 'chibi' ? this.personaChibi : this.personaPaper;
    const text = this.personas[index];
    if (typeof text === 'string' && text.trim().length > 0) {
      return text.trim();
    }
    // 空槽位按各自界面的默认性格兜底
    return mode === 'chibi' ? PET_PENGUIN_PERSONA : PET_PERSONA;
  }

  setPersonas(list: string[], paper: number, chibi: number): void {
    for (let i = 0; i < PERSONA_SLOTS; i++) {
      const value = list[i];
      this.personas[i] = typeof value === 'string' ? value : '';
    }
    this.personaPaper = this.toPersonaIndex(paper);
    this.personaChibi = this.toPersonaIndex(chibi);
    this.persist(KEY_PERSONAS, JSON.stringify(this.personas));
    this.persist(KEY_PERSONA_PAPER, this.personaPaper.toString());
    this.persist(KEY_PERSONA_CHIBI, this.personaChibi.toString());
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

  getMessages(): PetMessage[] {
    return this.messages.slice();
  }

  getPenguin(): string {
    return this.penguin;
  }

  getStoryStage(): number {
    return this.storyStage;
  }

  setStoryStage(stage: number): void {
    if (stage < 0 || stage === this.storyStage) {
      return;
    }
    this.storyStage = stage;
    this.persist(KEY_STORY, stage.toString());
  }

  // 五个书签记录的轮次下标（从最早一轮数起），-1 表示未插入。
  getBookmarks(): number[] {
    return this.bookmarks.slice();
  }

  setBookmark(slot: number, roundIndex: number): void {
    if (slot < 0 || slot >= BOOKMARK_SLOTS || roundIndex < 0 || this.bookmarks[slot] === roundIndex) {
      return;
    }
    this.bookmarks[slot] = roundIndex;
    this.persist(KEY_BOOKMARKS, JSON.stringify(this.bookmarks));
  }

  // 最近一轮的三个选项，重启后还能接着用。
  getLastChoices(): string[] {
    return this.lastChoices.slice();
  }

  setLastChoices(list: string[]): void {
    const next: string[] = [];
    for (let i = 0; i < list.length && i < 3; i++) {
      if (typeof list[i] === 'string' && list[i].length > 0) {
        next.push(list[i]);
      }
    }
    this.lastChoices = next;
    this.persist(KEY_CHOICES, JSON.stringify(next));
  }

  // 只保存最近一轮的企鹅表情，不保留过去的。
  setPenguin(key: string): void {
    if (!this.isPenguinKey(key) || key === this.penguin) {
      return;
    }
    this.penguin = key;
    this.persist(KEY_PENGUIN, key);
  }

  // 把「用户一句 + 角色一句」拼成一轮，供左右滑动回看使用。
  getRounds(): ChatRound[] {
    const out: ChatRound[] = [];
    let userText = '';
    let userTs = 0;
    for (let i = 0; i < this.messages.length; i++) {
      const item = this.messages[i];
      if (item.role === 'user') {
        userText = item.text;
        userTs = item.ts;
      } else {
        const round: ChatRound = {
          yourText: userText,
          reply: item.text,
          emotion: item.emotion,
          inner: typeof item.inner === 'string' ? item.inner : '',
          title: typeof item.title === 'string' ? item.title : '',
          ts: item.ts
        };
        out.push(round);
        userText = '';
        userTs = 0;
      }
    }
    if (userText.length > 0) {
      const pending: ChatRound = {
        yourText: userText,
        reply: '',
        emotion: '',
        inner: '',
        title: '',
        ts: userTs
      };
      out.push(pending);
    }
    return out;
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
    let lastAssistant = -1;
    for (let i = start; i < this.messages.length; i++) {
      if (this.messages[i].role === 'assistant') {
        lastAssistant = i;
      }
    }
    for (let i = start; i < this.messages.length; i++) {
      const item = this.messages[i];
      let content = typeof item.raw === 'string' && item.raw.length > 0 ? item.raw : item.text;
      // 历史里的角色回复必须带上标签，否则模型会照着历史的样子把内心和选项全省掉
      if (item.role === 'assistant') {
        const title = typeof item.title === 'string' ? item.title : '';
        if (content.indexOf('【标题') < 0 && title.length > 0) {
          content = '【标题：' + title + '】\n' + content;
        }
        if (content.indexOf('【表情') < 0 && item.emotion.length > 0) {
          content = content + '\n【表情：' + item.emotion + '】';
        }
        const inner = typeof item.inner === 'string' ? item.inner : '';
        if (content.indexOf('【内心') < 0 && inner.length > 0) {
          content = content + '\n【内心：' + inner + '】';
        }
        // 旧记录没有企鹅标签，给最近一条补上，避免模型照着省略
        if (i === lastAssistant && content.indexOf('【企鹅') < 0) {
          content = content + '\n【企鹅：' + penguinLabelFromKey(this.penguin) + '】';
        }
      }
      const turn: ChatTurn = {
        role: item.role,
        content: content
      };
      out.push(turn);
    }
    return out;
  }

  addMessage(role: string, text: string, emotion: string, inner: string = '', raw: string = '',
    title: string = ''): void {
    const msg: PetMessage = {
      role: role,
      text: text,
      emotion: emotion,
      ts: Date.now(),
      inner: inner,
      title: title,
      raw: raw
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
    this.penguin = 'cold';
    this.bookmarks = [-1, -1, -1, -1, -1];
    this.storyStage = 0;
    this.persist(KEY_STORY, '0');
    this.persist(KEY_MESSAGES, '[]');
    this.persist(KEY_MEMORIES, '[]');
    this.persist(KEY_PENGUIN, 'cold');
    this.persist(KEY_BOOKMARKS, '[-1,-1,-1,-1,-1]');
    this.persistTotal();
  }
}
