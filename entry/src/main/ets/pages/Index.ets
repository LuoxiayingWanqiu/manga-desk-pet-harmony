import { common, Want } from '@kit.AbilityKit';
import { formInfo, formProvider } from '@kit.FormKit';
import { componentSnapshot, promptAction } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import {
  ChatTurn,
  ChatRound,
  PET_PERSONA,
  PET_PINK_DEEP,
  PET_PAPER,
  PetConfig,
  PetMemory,
  PetMessage,
  ReminderHit,
  createDefaultConfig
} from '../model/PetModels';
import { AiService } from '../service/AiService';
import { innerThought, localReply, shouldRemember } from '../service/Lines';
import {
  innerKeyOf,
  resolveEmotion,
  resolvePenguin,
  splitEmotion,
  splitInner,
  splitPenguin,
  splitTitle
} from '../service/Emotions';
import { splitChoices } from '../service/Choices';
import { BOOKMARK_SLOTS, PetStore } from '../service/PetStore';
import { KeyStore } from '../service/KeyStore';
import { ReminderService } from '../service/ReminderService';
import { MangaPage } from '../components/MangaPage';
import { ChibiStage } from '../components/ChibiStage';
import { BookmarkStage } from '../components/BookmarkStage';
import { DesktopPanel, MemoryPanel, MenuPanel, PersonaPanel, SettingsPanel, StoryPanel } from '../components/Panels';
import { STORY_STAGES, nextStageIndex, storyInstruction } from '../service/Story';
import { WidgetBridge, WidgetPayload } from '../service/WidgetBridge';

@Entry
@Component
struct Index {
  @State mode: string = 'paper';
  @State config: PetConfig = createDefaultConfig();
  @State yourText: string = '';
  @State reply: string = '';
  @State replyTag: string = '';
  @State replyTitle: string = '';
  @State inner: string = '';
  @State expr: string = '冷淡';
  @State choices: string[] = [];
  @State reaction: string = '';
  @State penguin: string = 'cold';
  @State typing: boolean = false;
  @State editing: boolean = false;
  @State draft: string = '';
  @State msgTotal: number = 0;
  @State memTotal: number = 0;
  @State memories: PetMemory[] = [];
  @State messages: PetMessage[] = [];
  @State historyOffset: number = 0;
  @State bookmarks: number[] = [-1, -1, -1, -1, -1];
  @State flipPixel: image.PixelMap | undefined = undefined;
  @State flipAngle: number = 0;
  @State flipShade: number = 0;
  @State flipForward: boolean = true;
  @State phase: number = 0;
  @State showMenu: boolean = false;
  @State showSettings: boolean = false;
  @State showMemory: boolean = false;
  @State showDesktop: boolean = false;
  @State showPersona: boolean = false;
  @State showStory: boolean = false;
  @State storyStage: number = 0;

  private store: PetStore = new PetStore();
  private appContext: common.UIAbilityContext | undefined = undefined;
  private timerId: number = -1;
  private requestSeq: number = 0;
  private lastActive: number = Date.now();
  private startedAt: number = Date.now();
  private lastPoll: number = 0;
  private pendingKey: string = '';
  private flipping: boolean = false;
  private pokeCount: number = 0;
  private bgCount: number = 0;
  private reactionSeq: number = 0;
  private ready: boolean = false;

  aboutToAppear(): void {
    this.startedAt = Date.now();
    this.lastActive = Date.now();
    this.bootstrap();
    this.timerId = setInterval(() => {
      this.tick();
    }, 120);
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
    }
  }

  private async bootstrap(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      this.appContext = context;
      await this.store.init(context);
      this.config = this.store.getConfig();
      this.penguin = this.store.getPenguin();
      this.msgTotal = this.store.getMsgTotal();
      this.memTotal = this.store.getMemoryCount();
      this.memories = this.store.getMemories();
      this.messages = this.store.getMessages();
      this.bookmarks = this.store.getBookmarks();
      this.storyStage = this.store.getStoryStage();
      console.info('[pet][boot] init ok, key_len=' + this.config.apiKey.length +
        ', msgs=' + this.msgTotal);
      this.greet();
      this.syncWidget();
    } catch (error) {
      console.info('[pet][boot] init failed');
      this.reply = '第一次见。最上面那一格是我给你留的位置，点一下就能说话。';
    }
    this.ready = true;
  }

  private greet(): void {
    const msgs = this.store.getMessages();
    // 有对话就回到最近一轮，不显示寒暄语
    let aiIndex = -1;
    for (let i = msgs.length - 1; i >= 0; i--) {
      if (msgs[i].role === 'assistant') {
        aiIndex = i;
        break;
      }
    }
    if (aiIndex >= 0) {
      const ai = msgs[aiIndex];
      let youText = '';
      for (let i = aiIndex - 1; i >= 0; i--) {
        if (msgs[i].role === 'user') {
          youText = msgs[i].text;
          break;
        }
      }
      const innerStored = typeof ai.inner === 'string' ? ai.inner : '';
      this.yourText = youText;
      this.reply = ai.text;
      this.replyTag = '';
      this.expr = resolveEmotion(ai.text, ai.emotion);
      this.replyTitle = typeof ai.title === 'string' ? ai.title : '';
      this.inner = innerStored.length > 0 ? innerStored : innerThought(innerKeyOf(this.expr));
      this.typing = false;
      this.choices = [];
      return;
    }
    if (this.msgTotal === 0) {
      this.reply = '第一次见。最上面那一格是我给你留的位置，点一下就能说话。';
      this.exprDefault();
      return;
    }
    const memory = this.store.latestMemory();
    if (memory.length > 0) {
      this.reply = '你回来啦。上次你提过：' + memory.substring(0, 14);
    } else {
      this.reply = '你回来啦。今天想聊点什么？';
    }
    this.exprDefault();
  }

  private exprDefault(): void {
    this.replyTag = '';
    this.inner = '';
    this.typing = false;
  }

  private touch(): void {
    this.lastActive = Date.now();
    if (this.pendingKey.length > 0) {
      ReminderService.ack(this.store.getReminderState(), this.pendingKey);
      this.store.persistReminder();
      this.pendingKey = '';
    }
  }

  private viewRound(): ChatRound | undefined {
    if (this.historyOffset <= 0) {
      return undefined;
    }
    const list = this.store.getRounds();
    const index = list.length - 1 - this.historyOffset;
    if (index < 0) {
      return undefined;
    }
    return list[index];
  }

  private displayYour(): string {
    const round = this.viewRound();
    return round === undefined ? this.yourText : round.yourText;
  }

  private displayReply(): string {
    const round = this.viewRound();
    return round === undefined ? this.reply : round.reply;
  }

  private displayTag(): string {
    const round = this.viewRound();
    return round === undefined ? this.replyTag : '';
  }

  private displayInner(): string {
    const round = this.viewRound();
    if (round === undefined) {
      return this.inner;
    }
    if (round.inner.length > 0) {
      return round.inner;
    }
    return innerThought(innerKeyOf(round.emotion));
  }

  // 顶部标题：第 N 话 + 这一话的标题
  private displayChapter(): string {
    const total = this.store.getRounds().length;
    if (this.historyOffset > 0) {
      const round = this.viewRound();
      if (round === undefined) {
        return '第 1 话　第一次见面';
      }
      const number = total - this.historyOffset;
      return this.chapterText(number, round.title);
    }
    if (total <= 0) {
      return '第 1 话　第一次见面';
    }
    return this.chapterText(total, this.replyTitle);
  }

  // 书签展开时显示：这一话的话数 + 标题
  private bookmarkChapters(): string[] {
    const rounds = this.store.getRounds();
    const out: string[] = [];
    for (let i = 0; i < BOOKMARK_SLOTS; i++) {
      const index = this.bookmarks[i];
      if (index < 0 || index >= rounds.length) {
        out.push('');
        continue;
      }
      const number = index + 1;
      let title = rounds[index].title;
      if (title.length === 0 && number === 1) {
        title = '第一次见面';
      }
      out.push(title.length > 0 ? '第 ' + number.toString() + ' 话\n' + title :
        '第 ' + number.toString() + ' 话');
    }
    return out;
  }

  // 旁白：直接取当前暗线阶段的地点
  private displayNarration(): string {
    const stage = this.storyStage < 0 ? 0 : Math.min(this.storyStage, STORY_STAGES.length - 1);
    return STORY_STAGES[stage].location;
  }

  // 每说一句最多推进一段，保证按顺序触发
  private advanceStory(text: string): void {
    const chapter = this.store.getRounds().length;
    const next = nextStageIndex(this.storyStage, chapter, text);
    if (next === this.storyStage) {
      return;
    }
    this.storyStage = next;
    this.store.setStoryStage(next);
  }

  private chapterText(number: number, title: string): string {
    const base = '第 ' + number.toString() + ' 话';
    if (title.length > 0) {
      return base + '　' + title;
    }
    if (number === 1) {
      return base + '　第一次见面';
    }
    return base;
  }

  private displayEmotion(): string {
    const round = this.viewRound();
    if (round === undefined) {
      return this.expr;
    }
    return round.emotion.length > 0 ? round.emotion : '冷淡';
  }

  private flipTo(forward: boolean, action: () => void): void {
    if (this.flipping) {
      action();
      return;
    }
    this.flipping = true;
    componentSnapshot.get('page_root').then((pixel: image.PixelMap) => {
      // 先把旧画面盖成一张"纸"，再在纸下面切换内容，最后让纸转走
      this.flipPixel = pixel;
      this.flipAngle = 0;
      this.flipShade = 0;
      this.flipForward = forward;
      action();
      this.getUIContext().animateTo({ duration: 460, curve: Curve.EaseInOut }, () => {
        this.flipAngle = forward ? 95 : -95;
        this.flipShade = 0.35;
      });
      setTimeout(() => {
        const old = this.flipPixel;
        this.flipPixel = undefined;
        this.flipping = false;
        if (old !== undefined) {
          old.release();
        }
      }, 480);
    }).catch(() => {
      action();
      this.flipping = false;
    });
  }

  private goOlder(): void {
    if (this.mode !== 'paper' || this.editing) {
      return;
    }
    this.touch();
    const total = this.store.getRounds().length;
    if (total <= 0) {
      return;
    }
    if (this.historyOffset >= total - 1) {
      this.getUIContext().getPromptAction().showToast({
        message: '已经是最早的一轮了'
      });
      return;
    }
    this.flipTo(true, () => {
      this.historyOffset += 1;
    });
  }

  private goNewer(): void {
    if (this.mode !== 'paper' || this.editing) {
      return;
    }
    this.touch();
    if (this.historyOffset > 0) {
      this.flipTo(false, () => {
        this.historyOffset -= 1;
      });
    }
  }

  private backToLatest(): void {
    if (this.historyOffset > 0) {
      this.flipTo(false, () => {
        this.historyOffset = 0;
      });
    }
  }

  private startEdit(): void {
    if (this.mode === 'paper' && this.historyOffset > 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '左滑回到最新一轮才能说话'
      });
      return;
    }
    this.touch();
    this.editing = true;
    this.draft = '';
    this.replyTag = '';
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('pet_chat_input');
      } catch (error) {
      }
    }, 180);
  }

  private cancelEdit(): void {
    this.editing = false;
    this.draft = '';
  }

  private flattenChoices(raw: string[]): string[] {
    const out: string[] = [];
    for (let i = 0; i < raw.length; i++) {
      if (raw[i].length > 0) {
        out.push(raw[i]);
      }
    }
    return out;
  }

  private pickChoice(text: string): void {
    if (this.historyOffset > 0) {
      return;
    }
    this.draft = text;
    this.send();
  }

  private clearReaction(): void {
    this.reactionSeq += 1;
    this.reaction = '';
  }

  private playReaction(name: string, ms: number): void {
    this.reactionSeq += 1;
    const seq = this.reactionSeq;
    // 先置空再赋值，强制 GIF 从头播放
    this.reaction = '';
    setTimeout(() => {
      if (seq !== this.reactionSeq) {
        return;
      }
      this.reaction = name;
      setTimeout(() => {
        if (seq !== this.reactionSeq) {
          return;
        }
        this.reaction = '';
      }, ms);
    }, 30);
  }

  private tapPanel(): void {
    this.touch();
    this.pokeCount += 1;
    if (this.pokeCount === 4) {
      this.playReaction('cry', 8600);
      return;
    }
    if (this.pokeCount === 5) {
      this.pokeCount = 0;
      this.playReaction('fly', 2100);
      return;
    }
    this.playReaction('kick', 1750);
  }

  private tapBackground(): void {
    if (this.mode !== 'chibi') {
      return;
    }
    this.touch();
    this.bgCount += 1;
    if (this.bgCount >= 3) {
      this.bgCount = 0;
      this.playReaction('wiggle', 5700);
    }
  }

  private send(): void {
    const text = this.draft.trim();
    this.editing = false;
    this.draft = '';
    if (text.length === 0) {
      return;
    }
    // 进入下一轮：点击累计与进行中的反应都清掉
    this.pokeCount = 0;
    this.clearReaction();
    this.touch();
    this.historyOffset = 0;
    this.requestSeq += 1;
    this.yourText = text;
    this.reply = '';
    this.replyTag = '';
    this.replyTitle = '';
    this.inner = '';
    this.typing = false;
    this.choices = [];
    this.store.addMessage('user', text, '');
    if (shouldRemember(text)) {
      this.store.addMemory(text, 'auto');
    }
    this.msgTotal = this.store.getMsgTotal();
    this.memTotal = this.store.getMemoryCount();
    this.memories = this.store.getMemories();
    this.messages = this.store.getMessages();
    this.advanceStory(text);
    this.ask(text);
  }

  private async ask(text: string): Promise<void> {
    const seq = this.requestSeq;
    if (this.config.apiKey.trim().length === 0 && this.appContext !== undefined) {
      const reloaded = KeyStore.load(this.appContext);
      if (reloaded.length > 0) {
        this.config.apiKey = reloaded;
      }
    }
    if (this.config.apiKey.trim().length === 0) {
      console.info('[pet][ask] apiKey empty, local fallback');
      try {
        this.getUIContext().getPromptAction().showToast({
          message: '没有读到 API Key，正在用本地台词。（设置 → API Key）',
          duration: 3000
        });
      } catch (error) {
      }
      const text2 = localReply(text);
      this.commitReply(text2, resolveEmotion(text2, ''), text2);
      return;
    }
    const turns = this.store.recentTurns(8);
    if (turns.length > 0) {
      const last = turns[turns.length - 1];
      if (last.role === 'user' && last.content === text) {
        turns.pop();
      }
    }
    const userTurn: ChatTurn = {
      role: 'user',
      content: text
    };
    turns.push(userTurn);
    try {
      const answer = await AiService.ask(this.config, turns, this.store.memoryDigest(6),
        storyInstruction(this.storyStage));
      if (seq !== this.requestSeq) {
        return;
      }
      const picked = splitChoices(answer);
      const titleParsed = splitTitle(picked.text);
      const innerParsed = splitInner(titleParsed.text);
      const parsed = splitEmotion(innerParsed.text);
      const penguinParsed = splitPenguin(parsed.text);
      const label = resolveEmotion(penguinParsed.text, parsed.emotion);
      const penguinKey = resolvePenguin(penguinParsed.text, penguinParsed.penguin);
      let options: string[] = this.flattenChoices(picked.choices);
      if (options.length < 3) {
        // 主回复没带齐选项：记一笔原始输出，再单独补一次
        console.info('[pet][choices] missing options, raw=' + answer);
        try {
          const extra = await AiService.suggestChoices(this.config, turns);
          const extraPicked = splitChoices(extra);
          const merged: string[] = [];
          for (let i = 0; i < 3; i++) {
            const value = picked.choices[i].length > 0 ? picked.choices[i] : extraPicked.choices[i];
            if (value.length > 0) {
              merged.push(value);
            }
          }
          if (merged.length > options.length) {
            options = merged;
          }
        } catch (error) {
          console.info('[pet][choices] retry failed');
        }
        if (seq !== this.requestSeq) {
          return;
        }
      }
      // 翻页期间新内容藏在截图下面，翻完直接就是完整样子，不逐字显示
      this.flipTo(false, () => {
        if (seq === this.requestSeq) {
          this.commitReply(penguinParsed.text, label, answer, innerParsed.inner, penguinKey,
            titleParsed.title);
          this.choices = options;
        }
      });
    } catch (error) {
      if (seq !== this.requestSeq) {
        return;
      }
      let message = '网络错误';
      if (error instanceof Error) {
        message = error.message;
      }
      this.typing = false;
      this.reply = '（连不上模型：' + message + '）';
      this.expr = '冷淡';
      this.inner = innerThought('neutral');
      this.store.addMessage('assistant', this.reply, '冷淡', this.inner);
      this.msgTotal = this.store.getMsgTotal();
    }
  }

  private commitReply(text: string, label: string, raw: string = '', innerText: string = '',
    penguinKey: string = '', title: string = ''): void {
    this.typing = false;
    this.replyTag = '';
    this.reply = text;
    this.replyTitle = title;
    this.expr = label;
    // 小人界面只记最近一张企鹅表情
    if (penguinKey.length > 0) {
      this.penguin = penguinKey;
      this.store.setPenguin(penguinKey);
    }
    const fallback = innerThought(innerKeyOf(label));
    this.inner = innerText.length > 0 ? innerText : fallback;
    this.store.addMessage('assistant', text, label, this.inner, raw, title);
    this.msgTotal = this.store.getMsgTotal();
    this.memTotal = this.store.getMemoryCount();
    this.memories = this.store.getMemories();
    this.messages = this.store.getMessages();
    this.syncWidget();
  }


  private tick(): void {
    this.phase = (this.phase + 0.055) % 6.2832;
    if (!this.ready) {
      return;
    }
    const now = Date.now();
    if (now - this.lastPoll < 2000) {
      return;
    }
    this.lastPoll = now;
    if (!this.config.remindOn) {
      return;
    }
    const result = ReminderService.poll(this.config, this.store.getReminderState(),
      this.lastActive, this.startedAt, now);
    if (result.changed) {
      this.store.persistReminder();
    }
    if (result.hit !== undefined) {
      this.showReminder(result.hit);
    }
  }

  private showReminder(hit: ReminderHit): void {
    this.requestSeq += 1;
    if (this.mode !== 'paper') {
      this.mode = 'paper';
    }
    this.editing = false;
    this.draft = '';
    this.typing = false;
    this.pendingKey = hit.key;
    this.historyOffset = 0;
    this.reply = hit.text;
    this.replyTag = '提醒';
    if (hit.key === 'sleep') {
      this.expr = '沉思';
    } else if (hit.key === 'comfort') {
      this.expr = '沉思';
    } else {
      this.expr = '开心';
    }
    this.inner = innerThought(innerKeyOf(this.expr));
    this.syncWidget();
  }

  private copyConfig(base: PetConfig): PetConfig {
    const cfg: PetConfig = {
      provider: base.provider,
      baseUrl: base.baseUrl,
      model: base.model,
      apiKey: base.apiKey,
      temperature: base.temperature,
      maxTokens: base.maxTokens,
      persona: base.persona,
      nameUser: base.nameUser,
      nameChar: base.nameChar,
      remindOn: base.remindOn
    };
    return cfg;
  }

  private saveSettings(cfg: PetConfig): void {
    this.config = cfg;
    this.store.updateConfig(cfg);
    this.showSettings = false;
    this.syncWidget();
    this.getUIContext().getPromptAction().showToast({
      message: '已保存。下一句就用新配置。'
    });
  }

  private syncWidget(): void {
    if (this.appContext === undefined) {
      return;
    }
    let countText = '第一次见面';
    if (this.msgTotal > 0) {
      countText = '第 ' + this.msgTotal.toString() + ' 次对话';
    }
    let bubble = this.reply;
    if (bubble.length === 0) {
      bubble = '点我，跟你说说话。';
    }
    const payload: WidgetPayload = {
      name: this.config.nameChar,
      count: countText,
      bubble: bubble,
      updated: Date.now()
    };
    WidgetBridge.writePayload(this.appContext, payload);
    WidgetBridge.updateForms(this.appContext, payload);
  }

  private addWidgetToDesktop(): void {
    const want: Want = {
      bundleName: 'com.example.mangadeskpet',
      abilityName: 'EntryFormAbility',
      parameters: {
        'ohos.extra.param.key.form_dimension': formInfo.FormDimension.Dimension_2_4,
        'ohos.extra.param.key.form_name': 'PetWidget',
        'ohos.extra.param.key.module_name': 'entry'
      }
    };
    try {
      formProvider.openFormManager(want);
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({
        message: '卡片管理页暂时打不开'
      });
    }
  }

  private openDesktopPanel(): void {
    this.showMenu = false;
    this.syncWidget();
    this.showDesktop = true;
  }

  private toggleRemind(enabled: boolean): void {
    const cfg = this.copyConfig(this.config);
    cfg.remindOn = enabled;
    this.config = cfg;
    this.store.updateConfig(cfg);
    if (!enabled) {
      this.touch();
    }
  }

  private openMode(mode: string): void {
    this.mode = mode;
    this.showMenu = false;
    this.clearReaction();
    if (mode !== 'paper') {
      this.editing = false;
      this.draft = '';
    }
  }

  // 把当前展示的这一轮写进某个书签
  private insertBookmark(): void {
    const rounds = this.store.getRounds();
    if (rounds.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '还没有可以标记的对话'
      });
      return;
    }
    const index = rounds.length - 1 - this.historyOffset;
    if (index < 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '这一轮已经不在记录里了'
      });
      return;
    }
    // 优先插进空书签，全部插满后才问要替换哪一个
    for (let i = 0; i < BOOKMARK_SLOTS; i++) {
      if (this.bookmarks[i] < 0) {
        this.setBookmarkSlot(i, index);
        return;
      }
    }
    try {
      this.getUIContext().getPromptAction().showActionMenu({
        title: '书签都插满了，要替换哪一个？',
        buttons: [
          { text: this.bookmarkLabel(0), color: '#333333' },
          { text: this.bookmarkLabel(1), color: '#333333' },
          { text: this.bookmarkLabel(2), color: '#333333' },
          { text: this.bookmarkLabel(3), color: '#333333' },
          { text: this.bookmarkLabel(4), color: '#333333' },
          { text: '取消', color: '#8A8A8A' }
        ]
      }).then((result: promptAction.ActionMenuSuccessResponse) => {
        if (result.index >= 0 && result.index < BOOKMARK_SLOTS) {
          this.applyBookmark(result.index, index);
        }
      }).catch(() => {
      });
    } catch (error) {
    }
  }

  private bookmarkLabel(slot: number): string {
    const round = this.bookmarks[slot];
    if (round < 0) {
      return '书签 ' + (slot + 1).toString() + '（空）';
    }
    return '书签 ' + (slot + 1).toString() + '（第 ' + (round + 1).toString() + ' 轮）';
  }

  private applyBookmark(slot: number, index: number): void {
    const existing = this.bookmarks[slot];
    if (existing < 0 || existing === index) {
      this.setBookmarkSlot(slot, index);
      return;
    }
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: '书签已经插在其他页面',
        message: '要把书签 ' + (slot + 1).toString() + ' 换到这一轮吗？',
        buttons: [
          { text: '取消', color: '#8A8A8A' },
          { text: '换到此页', color: '#C61870' }
        ]
      }).then((result: promptAction.ShowDialogSuccessResponse) => {
        if (result.index === 1) {
          this.setBookmarkSlot(slot, index);
        }
      }).catch(() => {
      });
    } catch (error) {
    }
  }

  private setBookmarkSlot(slot: number, index: number): void {
    this.store.setBookmark(slot, index);
    this.bookmarks = this.store.getBookmarks();
    this.getUIContext().getPromptAction().showToast({
      message: '书签 ' + (slot + 1).toString() + ' 已插在第 ' + (index + 1).toString() + ' 轮'
    });
  }

  // 从书签界面跳到该书签记录的那一轮
  private openBookmarkedRound(slot: number): void {
    const rounds = this.store.getRounds();
    const index = this.bookmarks[slot];
    if (index < 0 || index >= rounds.length) {
      this.getUIContext().getPromptAction().showToast({
        message: '这个书签还没有插在任何一页'
      });
      return;
    }
    this.openMode('paper');
    this.historyOffset = rounds.length - 1 - index;
  }

  private openSettingsPanel(): void {
    this.showMenu = false;
    this.showSettings = true;
  }

  private openMemoryPanel(): void {
    this.showMenu = false;
    this.memories = this.store.getMemories();
    this.messages = this.store.getMessages();
    this.memTotal = this.store.getMemoryCount();
    this.showMemory = true;
  }

  private openPersonaPanel(): void {
    this.showMenu = false;
    this.showPersona = true;
  }

  private openStoryPanel(): void {
    this.showMenu = false;
    this.showStory = true;
  }

  private savePersona(text: string): void {
    const cfg = this.copyConfig(this.config);
    cfg.persona = text.length > 0 ? text : PET_PERSONA;
    this.config = cfg;
    this.store.updateConfig(cfg);
    this.showPersona = false;
    this.getUIContext().getPromptAction().showToast({
      message: '性格已保存，下一句生效。'
    });
  }

  private confirmClear(): void {
    this.showMenu = false;
    this.getUIContext().showAlertDialog({
      title: '撕毁',
      message: '撕毁全部对话与过往经历？插着的书签也会一起清空。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '撕毁',
        fontColor: PET_PINK_DEEP,
        action: () => {
          this.clearAll();
        }
      }
    });
  }

  private clearAll(): void {
    this.store.clear();
    this.requestSeq += 1;
    this.yourText = '';
    this.reply = '都忘了。我们重新开始。';
    this.replyTag = '';
    this.inner = '（……刚才那些，都不算数了吗。）';
    this.expr = '冷淡';
    this.typing = false;
    this.editing = false;
    this.draft = '';
    this.msgTotal = 0;
    this.memTotal = 0;
    this.memories = [];
    this.messages = [];
    this.historyOffset = 0;
    this.replyTitle = '';
    this.bookmarks = this.store.getBookmarks();
    this.storyStage = 0;
    this.pendingKey = '';
    this.showMemory = false;
    this.syncWidget();
    this.getUIContext().getPromptAction().showToast({
      message: '已撕毁'
    });
  }

  @Builder
  settingsOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showSettings = false;
      })
      SettingsPanel({
        initial: this.config,
        onSave: (cfg: PetConfig) => {
          this.saveSettings(cfg);
        },
        onClose: () => {
          this.showSettings = false;
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  memoryOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showMemory = false;
      })
      MemoryPanel({
        messages: this.messages,
        charName: this.config.nameChar,
        onClose: () => {
          this.showMemory = false;
        },
        onClear: () => {
          this.confirmClear();
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  personaOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showPersona = false;
      })
      PersonaPanel({
        initialPersona: this.config.persona,
        onSave: (persona: string) => {
          this.savePersona(persona);
        },
        onClose: () => {
          this.showPersona = false;
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  storyOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showStory = false;
      })
      StoryPanel({
        stage: this.storyStage,
        onClose: () => {
          this.showStory = false;
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  desktopOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showDesktop = false;
      })
      DesktopPanel({
        charName: this.config.nameChar,
        onClose: () => {
          this.showDesktop = false;
        },
        onAddWidget: () => {
          this.showDesktop = false;
          this.addWidgetToDesktop();
        },
        onSyncWidget: () => {
          this.syncWidget();
          this.getUIContext().getPromptAction().showToast({
            message: '已同步到桌面卡片'
          });
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  menuOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showMenu = false;
      })
      MenuPanel({
        mode: this.mode,
        remindOn: this.config.remindOn,
        onClose: () => {
          this.showMenu = false;
        },
        onSpeak: () => {
          this.showMenu = false;
          this.startEdit();
        },
        onMode: (mode: string) => {
          this.openMode(mode);
        },
        onToggleRemind: (enabled: boolean) => {
          this.toggleRemind(enabled);
        },
        onSettings: () => {
          this.openSettingsPanel();
        },
        onMemory: () => {
          this.openMemoryPanel();
        },
        onStory: () => {
          this.openStoryPanel();
        },
        onPersona: () => {
          this.openPersonaPanel();
        },
        onDesktop: () => {
          this.openDesktopPanel();
        },
        onClear: () => {
          this.confirmClear();
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.mode === 'paper') {
        MangaPage({
          chapterText: this.displayChapter(),
          userName: this.config.nameUser,
          charName: this.config.nameChar,
          yourText: this.displayYour(),
          replyText: this.displayReply(),
          replyTag: this.displayTag(),
          innerText: this.displayInner(),
          typing: this.historyOffset > 0 ? false : this.typing,
          editing: this.historyOffset > 0 ? false : this.editing,
          draft: this.draft,
          msgTotal: this.msgTotal,
          memTotal: this.memTotal,
          phase: this.phase,
          narration: this.displayNarration(),
          emotion: this.displayEmotion(),
          showHistory: this.historyOffset > 0,
          choices: this.historyOffset > 0 ? [] : this.choices,
          onPickChoice: (text: string) => {
            this.pickChoice(text);
          },
          onBackLatest: () => {
            this.backToLatest();
          },
          onTapYou: () => {
            this.startEdit();
          },
          onDraftChange: (value: string) => {
            this.draft = value;
          },
          onSend: () => {
            this.send();
          },
          onCancelEdit: () => {
            this.cancelEdit();
          },
          onOpenChibi: () => {
            this.openMode('chibi');
          },
          onOpenBookmark: () => {
            this.openMode('bookmark');
          },
          onInsertBookmark: () => {
            this.insertBookmark();
          },
          onOpenMenu: () => {
            this.showMenu = true;
          }
        })
      } else if (this.mode === 'chibi') {
        ChibiStage({
          charName: this.config.nameChar,
          replyText: this.reply,
          yourText: this.yourText,
          editing: this.editing,
          draft: this.draft,
          msgTotal: this.msgTotal,
          memTotal: this.memTotal,
          phase: this.phase,
          reaction: this.reaction,
          penguin: this.penguin,
          onStartEdit: () => {
            this.startEdit();
          },
          onTapBackground: () => {
            this.tapBackground();
          },
          onDraftChange: (value: string) => {
            this.draft = value;
          },
          onSend: () => {
            this.send();
          },
          onCancelEdit: () => {
            this.cancelEdit();
          },
          onBack: () => {
            this.openMode('paper');
          },
          onBookmark: () => {
            this.openMode('bookmark');
          },
          onMenu: () => {
            this.showMenu = true;
          },
          onTapHer: () => {
            this.tapPanel();
          }
        })
      } else {
        BookmarkStage({
          chapters: this.bookmarkChapters(),
          onOpenRound: (slot: number) => {
            this.openBookmarkedRound(slot);
          },
          onBack: () => {
            this.openMode('paper');
          },
          onMenu: () => {
            this.showMenu = true;
          }
        })
      }

      if (this.flipPixel !== undefined) {
        Stack() {
          Image(this.flipPixel)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Fill)
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#000000')
            .opacity(this.flipShade)
        }
        .width('100%')
        .height('100%')
        .rotate({
          y: 1,
          angle: this.flipAngle,
          centerX: this.flipForward ? '100%' : '0%',
          centerY: '50%',
          perspective: 1200
        })
        .shadow({ radius: 18, color: '#33000000', offsetX: this.flipForward ? -10 : 10, offsetY: 0 })
        .hitTestBehavior(HitTestMode.None)
      }

      if (this.showSettings) {
        this.settingsOverlay()
      }
      if (this.showMemory) {
        this.memoryOverlay()
      }
      if (this.showPersona) {
        this.personaOverlay()
      }
      if (this.showStory) {
        this.storyOverlay()
      }
      if (this.showDesktop) {
        this.desktopOverlay()
      }
      if (this.showMenu) {
        this.menuOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PET_PAPER)
    .id('page_root')
    .gesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 6 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX > 42) {
            this.goOlder();
          } else if (event.offsetX < -42) {
            this.goNewer();
          }
        })
    )
  }
}
