import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { formInfo, formProvider } from '@kit.FormKit';
import { componentSnapshot, promptAction } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import {
  ChatTurn,
  ChatRound,
  PET_INK,
  PET_PENGUIN_PERSONA,
  PET_PERSONA,
  PET_PINK_DEEP,
  PET_PAPER,
  PetConfig,
  PetMemory,
  PetMessage,
  createDefaultConfig
} from '../model/PetModels';
import { AiService } from '../service/AiService';
import { Bgm } from '../service/Bgm';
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
import { Sfx } from '../service/Sfx';
import { vibrator } from '@kit.SensorServiceKit';
import { MangaPage } from '../components/MangaPage';
import { ChibiStage } from '../components/ChibiStage';
import { BookmarkStage } from '../components/BookmarkStage';
import { MePage } from '../components/MePage';
import { DesktopPanel, MemoryPanel, MenuPanel, PersonaPanel, SettingsPanel, StoryPanel } from '../components/Panels';
import { STORY_STAGES, nextStageIndex, storyInstruction } from '../service/Story';
import { WidgetBridge, WidgetExchange, WidgetPayload } from '../service/WidgetBridge';

// 打字机速度：视觉小说的经典手感约 30ms/字，但中文单字信息量大，约 90ms 一个字读起来更自然
const TYPE_INTERVAL: number = 90;
// 开屏动画时长（毫秒）：走完后停在标题画面，等玩家点击进入
const SPLASH_MS: number = 2400;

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
  // 五条性格：漫画和小人各用其中一条，对话历史仍然共用
  @State personas: string[] = [PET_PERSONA, PET_PENGUIN_PERSONA, '', '', ''];
  @State personaPaper: number = 0;
  @State personaChibi: number = 1;
  // 小人界面的打字机输出：typeShown 是气泡里已经吐出来的字
  @State typeShown: string = '';
  @State typingNow: boolean = false;
  @State bobTick: number = 0;
  // 开屏：系统启动窗口一闪而过后，停在标题画面上等点击进入
  @State splashOn: boolean = true;
  @State splashReady: boolean = false;
  // 背景音乐默认关闭，点右上角的音符才开始循环
  // 防社死开关：默认关闭，开启后连点两次底部标题才退出
  @State panicOn: boolean = false;
  @State bgmOn: boolean = false;
  // 「我的」资料就存在本地
  @State meName: string = '';
  @State meSchool: string = '';
  @State meBirthday: string = '';

  private store: PetStore = new PetStore();
  private sfx: Sfx = new Sfx();
  private bgm: Bgm = new Bgm();
  private appContext: common.UIAbilityContext | undefined = undefined;
  private timerId: number = -1;
  private requestSeq: number = 0;
  private panicLastTap: number = 0;
  private flipping: boolean = false;
  private pokeCount: number = 0;
  private bgCount: number = 0;
  private reactionSeq: number = 0;
  private ready: boolean = false;
  // 应用是否在前台：写进卡片数据，决定卡片显示角色还是开屏那张图
  private appAlive: boolean = false;
  private splashTimerId: number = -1;
  private typeTimerId: number = -1;
  private typeFull: string = '';
  private typeIndex: number = 0;

  aboutToAppear(): void {
    this.bootstrap();
    // 动画走完就停住，露出「点击进入游戏」，不自动消失
    this.splashTimerId = setTimeout(() => {
      this.splashReady = true;
    }, SPLASH_MS);
    this.timerId = setInterval(() => {
      this.tick();
    }, 120);
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
    }
    if (this.splashTimerId >= 0) {
      clearTimeout(this.splashTimerId);
    }
    this.stopTyping();
    this.sfx.release();
    this.bgm.release();
  }

  // 回到前台时，看看桌面卡片有没有替玩家点了某个选项
  onPageShow(): void {
    this.appAlive = true;
    this.consumePendingInput();
    this.refreshFromDisk();
  }

  // 卡片可能在后台自己聊过一轮，回到前台先把磁盘上的最新状态读回来
  private async refreshFromDisk(): Promise<void> {
    if (!this.ready || this.typingNow || this.editing) {
      return;
    }
    await this.store.reload();
    this.ingestWidgetExchange();
    this.msgTotal = this.store.getMsgTotal();
    this.memTotal = this.store.getMemoryCount();
    this.memories = this.store.getMemories();
    this.messages = this.store.getMessages();
    this.bookmarks = this.store.getBookmarks();
    this.storyStage = this.store.getStoryStage();
    this.penguin = this.store.getPenguin();
    this.historyOffset = 0;
    this.greet();
    this.syncWidget();
  }

  // 把卡片后台聊完的那一轮收进正式存档，收过就不重复
  private ingestWidgetExchange(): void {
    if (this.appContext === undefined) {
      return;
    }
    const raw = WidgetBridge.readPendingExchange(this.appContext);
    if (raw.length === 0) {
      return;
    }
    WidgetBridge.clearPendingExchange(this.appContext);
    let ex: WidgetExchange;
    try {
      ex = JSON.parse(raw) as WidgetExchange;
    } catch (error) {
      return;
    }
    // 卡片这一轮的表情、选项、剧情每次都以卡片为准。
    // 这些放在消息去重之前：去重只负责不重复记对话，不能把它连带跳过，
    // 否则应用里的企鹅图还是旧的，回到桌面又会被应用推回去。
    if (ex.penguin.length > 0) {
      this.penguin = ex.penguin;
      this.store.setPenguin(ex.penguin);
    }
    const picks: string[] = [];
    if (ex.c1.length > 0) {
      picks.push(ex.c1);
    }
    if (ex.c2.length > 0) {
      picks.push(ex.c2);
    }
    if (ex.c3.length > 0) {
      picks.push(ex.c3);
    }
    if (picks.length > 0) {
      this.store.setLastChoices(picks);
    }
    this.store.setStoryStage(ex.stage);
    // 对话本身按「用户一句 + 回复一句」去重，收过就不再收
    const msgs = this.store.getMessages();
    let lastUser = '';
    let lastReply = '';
    for (let i = msgs.length - 1; i >= 0; i--) {
      const item = msgs[i];
      if (item.role === 'assistant' && lastReply.length === 0) {
        lastReply = item.text;
      } else if (item.role === 'user' && lastUser.length === 0) {
        lastUser = item.text;
      }
      if (lastUser.length > 0 && lastReply.length > 0) {
        break;
      }
    }
    if (lastReply === ex.reply && lastUser === ex.user) {
      return;
    }
    this.store.addMessage('user', ex.user, '');
    this.store.addMessage('assistant', ex.reply, ex.label, ex.inner, ex.raw, ex.title);
  }

  private consumePendingInput(): void {
    if (!this.ready || this.appContext === undefined) {
      return;
    }
    const text = WidgetBridge.readPendingInput(this.appContext);
    if (text.length === 0) {
      return;
    }
    const pendingMode = WidgetBridge.readPendingMode(this.appContext);
    WidgetBridge.clearPendingInput(this.appContext);
    // 卡片上是在小人模式点的，就按小人模式发
    if ((pendingMode === 'chibi' || pendingMode === 'paper') && pendingMode !== this.mode) {
      this.openMode(pendingMode);
    }
    this.draft = text;
    this.send();
  }

  // 小人界面：逐字吐字，每出一个字让企鹅弹一下
  private startTyping(text: string): void {
    this.stopTyping();
    this.typeFull = text;
    this.typeIndex = 0;
    this.typeShown = '';
    this.typingNow = text.length > 0;
    if (!this.typingNow) {
      return;
    }
    this.typeTimerId = setInterval(() => {
      if (this.typeIndex >= this.typeFull.length) {
        this.typeShown = this.typeFull;
        this.typingNow = false;
        this.stopTyping();
        return;
      }
      this.typeIndex += 1;
      this.typeShown = this.typeFull.substring(0, this.typeIndex);
      this.bobTick = this.bobTick === 0 ? 1 : 0;
    }, TYPE_INTERVAL);
  }

  private stopTyping(): void {
    if (this.typeTimerId >= 0) {
      clearInterval(this.typeTimerId);
      this.typeTimerId = -1;
    }
  }

  private async bootstrap(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      this.appContext = context;
      await this.store.init(context);
      await this.sfx.init(context);
      await this.bgm.init(context);
      // 上次在卡片上聊的那一轮，启动时收进来
      this.ingestWidgetExchange();
      this.config = this.store.getConfig();
      this.panicOn = this.config.panicOn;
      this.penguin = this.store.getPenguin();
      this.msgTotal = this.store.getMsgTotal();
      this.memTotal = this.store.getMemoryCount();
      this.memories = this.store.getMemories();
      this.messages = this.store.getMessages();
      this.bookmarks = this.store.getBookmarks();
      this.storyStage = this.store.getStoryStage();
      this.personas = this.store.getPersonas();
      this.personaPaper = this.store.getPersonaPaper();
      this.personaChibi = this.store.getPersonaChibi();
      const me = this.store.getMeInfo();
      this.meName = me.nickname;
      this.meSchool = me.school;
      this.meBirthday = me.birthday;
      console.info('[pet][boot] init ok, key_len=' + this.config.apiKey.length +
        ', msgs=' + this.msgTotal);
      this.greet();
      this.appAlive = true;
      this.syncWidget();
    } catch (error) {
      console.info('[pet][boot] init failed');
      this.reply = '第一次见。最上面那一格是我给你留的位置，点一下就能说话。';
    }
    this.ready = true;
    this.consumePendingInput();
  }

  private greet(): void {
    const msgs = this.store.getMessages();
    // 有对话就回到最近一轮，不显示寒暄语；跳过没有正文的旧回复，避免一进来就是空气泡
    let aiIndex = -1;
    for (let i = msgs.length - 1; i >= 0; i--) {
      if (msgs[i].role === 'assistant' && msgs[i].text.trim().length > 0) {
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
      this.choices = this.store.getLastChoices();
      return;
    }
    if (this.msgTotal === 0) {
      this.reply = '第一次见。最上面那一格是我给你留的位置，点一下就能说话。';
      this.choices = this.presetChoices();
      this.exprDefault();
      return;
    }
    const memory = this.store.latestMemory();
    if (memory.length > 0) {
      this.reply = '你回来啦。上次你提过：' + memory.substring(0, 14);
    } else {
      this.reply = '你回来啦。今天想聊点什么？';
    }
    this.choices = this.presetChoices();
    this.exprDefault();
  }

  private exprDefault(): void {
    this.replyTag = '';
    this.inner = '';
    this.typing = false;
  }

  // 第一话还没有任何历史时给的三个开场选项
  private presetChoices(): string[] {
    return ['你好。', '我可以坐在这里吗？', '你在等谁？'];
  }

  // 这一轮的选项：清洗后先落盘，再推卡片。
  // 卡片只在这一个地方被推送，保证推出去的就是刚定下来的那一组，不会慢一轮。
  private applyChoices(options: string[]): void {
    const picks: string[] = [];
    for (let i = 0; i < 3; i++) {
      const value = i < options.length ? options[i] : '';
      if (typeof value === 'string' && value.trim().length > 0) {
        picks.push(value.trim());
      }
    }
    if (picks.length === 0) {
      const preset = this.presetChoices();
      for (let i = 0; i < preset.length; i++) {
        picks.push(preset[i]);
      }
    }
    this.choices = picks;
    this.store.setLastChoices(picks);
    this.syncWidget();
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
    // GIF 没了，声音也一起停
    this.sfx.stopAll();
  }

  // 平板偶尔会报 14600101（振动服务不可用 / 设备被占用 / 系统触感开关被关闭），
  // 按官方建议间隔重试，最多三次；都不行就安静放弃，不影响 GIF 和音效。
  private vibrateKick(): void {
    this.tryVibrate(1);
  }

  private tryVibrate(attempt: number): void {
    const usage = attempt === 2 ? 'touch' : 'physicalFeedback';
    try {
      vibrator.startVibration({
        type: 'time',
        duration: 320
      }, {
        id: 0,
        usage: usage
      }).catch((error: BusinessError) => {
        console.info('[pet][vibrate] attempt ' + attempt.toString() + ' failed: ' +
          error.code.toString());
        if (attempt < 3) {
          setTimeout(() => {
            this.tryVibrate(attempt + 1);
          }, attempt * 300);
        }
      });
    } catch (error) {
      console.info('[pet][vibrate] start threw');
    }
  }

  // 防社死：先把卡片切成未启动状态，停掉声音和打字，再退出应用
  private panicExit(): void {
    this.requestSeq += 1;
    this.stopTyping();
    this.typingNow = false;
    this.sfx.stopAll();
    this.bgm.release();
    this.appAlive = false;
    this.syncWidget();
    const ctx = this.appContext;
    // 先把卡片收起，再让应用退到后台（等同回到桌面），进程保留
    setTimeout(() => {
      if (ctx !== undefined) {
        ctx.moveAbilityToBackground().catch(() => {
          ctx.terminateSelf().catch(() => {
          });
        });
      }
    }, 400);
  }

  // 连点两次才算：第一次只记时间，700ms 内再点一次才退出
  private panicTap(): void {
    if (!this.panicOn) {
      return;
    }
    const now = Date.now();
    if (now - this.panicLastTap <= 700) {
      this.panicLastTap = 0;
      this.panicExit();
      return;
    }
    this.panicLastTap = now;
  }

  private playReaction(name: string, ms: number): void {
    this.reactionSeq += 1;
    const seq = this.reactionSeq;
    // 飞踢出招时让手机震一下
    if (name === 'fly') {
      this.vibrateKick();
    }
    // 声音和 GIF 同时开始
    this.sfx.playFor(name);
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
        // GIF 播完，声音跟着结束
        this.sfx.stopAll();
      }, ms);
    }, 30);
  }

  private tapPanel(): void {
    this.pokeCount += 1;
    if (this.pokeCount === 4) {
      this.playReaction('cry', 8300);
      return;
    }
    if (this.pokeCount === 5) {
      this.pokeCount = 0;
      // 飞踢音效是前摇 2.52 秒 + 受击 0.8 秒，GIF 跟着延长到能播完
      this.playReaction('fly', 3330);
      return;
    }
    this.playReaction('kick', 2300);
  }

  private tapBackground(): void {
    if (this.mode !== 'chibi') {
      return;
    }
    this.bgCount += 1;
    // 三下触发扭动，累计到五下再触发另一段，然后清零重新数
    if (this.bgCount >= 5) {
      this.bgCount = 0;
      this.playReaction('back5', 7300);
      return;
    }
    if (this.bgCount === 3) {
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
    this.historyOffset = 0;
    this.requestSeq += 1;
    // 上一句还没吐完就直接收尾，避免两句话叠在一起
    this.stopTyping();
    this.typingNow = false;
    this.typeShown = '';
    this.yourText = text;
    // 不清空上一句：等待回复期间气泡保持上一句，而不是退回默认提示语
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

  // 把完整回复里的所有标签（标题/表情/企鹅/内心/选项）去掉，剩下的就是她说的话
  private recoverBody(answer: string): string {
    let rest = answer.replace(/【[^】]*】/g, '\n');
    rest = rest.replace(/\[[^\]]*\]/g, '\n');
    rest = rest.replace(/^[>*-]*\s*选项\s*[1一2三][^\n]*$/gm, '');
    return rest.replace(/\n{2,}/g, '\n').trim();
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
      this.syncWidget();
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
      // 性格按当前界面取：小人界面用小人那条，漫画界面用漫画那条；历史还是同一份
      const persona = this.store.personaFor(this.mode === 'chibi' ? 'chibi' : 'paper');
      // 「我的」里的昵称、学校、生日作为独立字段进提示词
      const meBits: string[] = [];
      if (this.meName.length > 0) {
        meBits.push('昵称「' + this.meName + '」');
      }
      if (this.meSchool.length > 0) {
        meBits.push('学校「' + this.meSchool + '」');
      }
      if (this.meBirthday.length > 0) {
        meBits.push('生日「' + this.meBirthday + '」');
      }
      let profile = '';
      if (meBits.length > 0) {
        profile = '对方资料：' + meBits.join('，') + '。请自然记住，不要生硬复述。';
      }
      const answer = await AiService.ask(this.config, turns, this.store.memoryDigest(6),
        storyInstruction(this.storyStage), persona, profile);
      if (seq !== this.requestSeq) {
        return;
      }
      const picked = splitChoices(answer);
      const titleParsed = splitTitle(picked.text);
      const innerParsed = splitInner(titleParsed.text);
      const parsed = splitEmotion(innerParsed.text);
      const penguinParsed = splitPenguin(parsed.text);
      let bodyText = penguinParsed.text;
      if (bodyText.length === 0) {
        // 兜底：万一模型把正文写在选项之后被切掉了，从完整回复里把正文捞回来
        bodyText = this.recoverBody(answer);
        console.info('[pet][chat] body recovered len=' + bodyText.length.toString());
      }
      const label = resolveEmotion(bodyText, parsed.emotion);
      const penguinKey = resolvePenguin(bodyText, penguinParsed.penguin);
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
      if (this.mode === 'chibi') {
        // 小人界面不翻页，直接在这个对话泡里逐字吐出来
        this.commitReply(bodyText, label, answer, innerParsed.inner, penguinKey,
          titleParsed.title);
        this.applyChoices(options);
        this.startTyping(this.reply);
      } else {
        // 漫画界面：翻页期间新内容藏在截图下面，翻完直接就是完整样子
        this.flipTo(false, () => {
          if (seq === this.requestSeq) {
            this.commitReply(bodyText, label, answer, innerParsed.inner, penguinKey,
              titleParsed.title);
            this.applyChoices(options);
          }
        });
      }
    } catch (error) {
      if (seq !== this.requestSeq) {
        return;
      }
      // 系统网络错误抛的是 BusinessError，不是 Error，需要单独取 code 才能判断原因
      let message = '网络错误';
      if (error instanceof Error) {
        message = error.message;
      } else {
        const be = error as BusinessError;
        if (be.code !== undefined) {
          message = 'code ' + be.code;
          if (be.message !== undefined && be.message.length > 0) {
            message = message + ' · ' + be.message;
          }
        }
      }
      console.info('[pet][chat] request failed: ' + message);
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
    // 同时出现「你是」和「凑企鹅」才放这段 GIF
    if (text.indexOf('你是') >= 0 && text.indexOf('凑企鹅') >= 0) {
      this.playReaction('chou', 5700);
    }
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
    // 卡片由 applyChoices 统一推送，这里不再推，避免用上一轮的选项覆盖新选项
  }


  private tick(): void {
    this.phase = (this.phase + 0.055) % 6.2832;
  }

  private saveSettings(cfg: PetConfig): void {
    this.config = cfg;
    this.panicOn = cfg.panicOn;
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
    // 卡片跟随对话记录：话数+标题、她最近一句、当前表情
    const total = this.store.getRounds().length;
    const countText = total > 0 ? this.chapterText(total, this.replyTitle) : '第 1 话　第一次见面';
    let bubble = this.reply;
    if (bubble.length === 0) {
      bubble = '点我，跟你说说话。';
    }
    // 选项只有一个来源：刚定下的这一轮 → 存档里的最近一轮 → 第一话预设
    let picks: string[] = this.choices;
    if (picks.length === 0) {
      picks = this.store.getLastChoices();
    }
    if (picks.length === 0) {
      picks = this.presetChoices();
    }
    const payload: WidgetPayload = {
      name: this.config.nameChar,
      count: countText,
      bubble: bubble,
      expr: this.expr,
      c1: picks.length > 0 ? picks[0] : '',
      c2: picks.length > 1 ? picks[1] : '',
      c3: picks.length > 2 ? picks[2] : '',
      mode: this.mode === 'chibi' ? 'chibi' : 'paper',
      penguin: this.penguin,
      alive: this.appAlive,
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

  private openMode(mode: string): void {
    this.mode = mode;
    this.showMenu = false;
    this.clearReaction();
    if (mode !== 'paper') {
      this.editing = false;
      this.draft = '';
    }
    // 切界面就换对应那首 BGM，开关状态保持不变
    if (mode === 'paper' || mode === 'chibi') {
      this.bgm.setMode(mode === 'chibi' ? 'chibi' : 'manga', this.bgmOn);
    }
  }

  private toggleBgm(): void {
    this.bgmOn = !this.bgmOn;
    this.bgm.setMode(this.mode === 'chibi' ? 'chibi' : 'manga', this.bgmOn);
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

  private saveMe(nickname: string, school: string, birthday: string): void {
    this.meName = nickname;
    this.meSchool = school;
    this.meBirthday = birthday;
    this.store.setMeInfo(nickname, school, birthday);
    this.getUIContext().getPromptAction().showToast({
      message: '资料已保存。'
    });
  }

  private openStoryPanel(): void {
    this.showMenu = false;
    this.showStory = true;
  }

  private savePersonas(list: string[], paper: number, chibi: number): void {
    this.store.setPersonas(list, paper, chibi);
    this.personas = this.store.getPersonas();
    this.personaPaper = this.store.getPersonaPaper();
    this.personaChibi = this.store.getPersonaChibi();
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
    this.choices = this.presetChoices();
    this.store.setLastChoices([]);
    this.bookmarks = this.store.getBookmarks();
    this.storyStage = 0;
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
        personas: this.personas,
        paperIndex: this.personaPaper,
        chibiIndex: this.personaChibi,
        onSave: (list: string[], paper: number, chibi: number) => {
          this.savePersonas(list, paper, chibi);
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
        emotion: this.expr,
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
        },
        panicOn: this.panicOn,
        onPanicToggle: (on: boolean) => {
          this.panicOn = on;
          const cfg = this.config;
          cfg.panicOn = on;
          this.store.updateConfig(cfg);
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
          onOpenMe: () => {
            this.openMode('me');
          },
          onInsertBookmark: () => {
            this.insertBookmark();
          },
          onOpenMenu: () => {
            this.showMenu = true;
          },
          onPanic: () => {
            this.panicTap();
          }
        })
      } else if (this.mode === 'chibi') {
        ChibiStage({
          charName: this.config.nameChar,
          replyText: this.typingNow ? this.typeShown : this.reply,
          typingNow: this.typingNow,
          bobTick: this.bobTick,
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
          },
          onPanic: () => {
            this.panicTap();
          }
        })
      } else if (this.mode === 'me') {
        MePage({
          nickname: this.meName,
          school: this.meSchool,
          birthday: this.meBirthday,
          onSave: (nickname: string, school: string, birthday: string) => {
            this.saveMe(nickname, school, birthday);
          },
          onBack: () => {
            this.openMode('paper');
          },
          onMenu: () => {
            this.showMenu = true;
          },
          onPanic: () => {
            this.panicTap();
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
          },
          onPanic: () => {
            this.panicTap();
          }
        })
      }

      // 右上角音乐开关：放在黑边以下，默认关闭，点一下循环播放
      if (this.mode === 'paper' || this.mode === 'chibi') {
        Text('♪')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.bgmOn ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.bgmOn ? PET_PINK_DEEP : '#FFFFFF')
          .border({ width: 2, color: PET_INK })
          .borderRadius(19)
          .width(38)
          .height(38)
          .textAlign(TextAlign.Center)
          .position({ x: '100%', y: 54 })
          .markAnchor({ x: '100%', y: 0 })
          .translate({ x: -14 })
          .onClick(() => {
            this.toggleBgm();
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

      // 开屏：动画走完后停在标题画面，下三分之一处出现「点击进入游戏」，点任意位置进入
      if (this.splashOn) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            Image($r('app.media.title_mygo'))
              .width('58%')
              .objectFit(ImageFit.Contain)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)

          Text('点击进入游戏')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(PET_INK)
            .backgroundColor('#E6FFFFFF')
            .borderRadius(16)
            .padding({ left: 18, right: 18, top: 9, bottom: 9 })
            .margin({ bottom: '26%' })
            .opacity(this.splashReady ? 1 : 0)
            .animation({ duration: 320, curve: Curve.EaseOut })
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#FFFFFF')
        .onClick(() => {
          if (this.splashReady) {
            this.splashOn = false;
          }
        })
        .hitTestBehavior(HitTestMode.Block)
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
