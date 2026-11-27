import { common, Want } from '@kit.AbilityKit';
import { formInfo, formProvider } from '@kit.FormKit';
import { componentSnapshot } from '@kit.ArkUI';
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
import { innerKeyOf, resolveEmotion, splitEmotion } from '../service/Emotions';
import { splitChoices } from '../service/Choices';
import { PetStore } from '../service/PetStore';
import { ReminderService } from '../service/ReminderService';
import { MangaPage } from '../components/MangaPage';
import { ChibiStage } from '../components/ChibiStage';
import { BookmarkStage } from '../components/BookmarkStage';
import { DesktopPanel, MemoryPanel, MenuPanel, OutfitPanel, PersonaPanel, SettingsPanel } from '../components/Panels';
import { WidgetBridge, WidgetPayload } from '../service/WidgetBridge';

@Entry
@Component
struct Index {
  @State mode: string = 'paper';
  @State config: PetConfig = createDefaultConfig();
  @State yourText: string = '';
  @State reply: string = '';
  @State replyTag: string = '';
  @State inner: string = '';
  @State expr: string = '冷淡';
  @State choices: string[] = [];
  @State typing: boolean = false;
  @State editing: boolean = false;
  @State draft: string = '';
  @State msgTotal: number = 0;
  @State memTotal: number = 0;
  @State memories: PetMemory[] = [];
  @State messages: PetMessage[] = [];
  @State historyOffset: number = 0;
  @State flipPixel: image.PixelMap | undefined = undefined;
  @State flipAngle: number = 0;
  @State flipShade: number = 0;
  @State flipForward: boolean = true;
  @State phase: number = 0;
  @State showMenu: boolean = false;
  @State showSettings: boolean = false;
  @State showMemory: boolean = false;
  @State showOutfit: boolean = false;
  @State showDesktop: boolean = false;
  @State showPersona: boolean = false;

  private store: PetStore = new PetStore();
  private appContext: common.UIAbilityContext | undefined = undefined;
  private timerId: number = -1;
  private requestSeq: number = 0;
  private lastActive: number = Date.now();
  private startedAt: number = Date.now();
  private lastPoll: number = 0;
  private pendingKey: string = '';
  private flipping: boolean = false;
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
      this.msgTotal = this.store.getMsgTotal();
      this.memTotal = this.store.getMemoryCount();
      this.memories = this.store.getMemories();
    this.messages = this.store.getMessages();
      this.greet();
      this.syncWidget();
    } catch (error) {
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
    if (this.historyOffset > 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '左滑回到最新一轮才能说话'
      });
      return;
    }
    this.touch();
    if (this.mode !== 'paper') {
      this.mode = 'paper';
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

  private pickChoice(text: string): void {
    if (this.historyOffset > 0) {
      return;
    }
    this.draft = text;
    this.send();
  }

  private send(): void {
    const text = this.draft.trim();
    this.editing = false;
    this.draft = '';
    if (text.length === 0) {
      return;
    }
    this.touch();
    this.historyOffset = 0;
    this.requestSeq += 1;
    this.yourText = text;
    this.reply = '';
    this.replyTag = '';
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
    this.ask(text);
  }

  private async ask(text: string): Promise<void> {
    const seq = this.requestSeq;
    if (this.config.apiKey.trim().length === 0) {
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
      const answer = await AiService.ask(this.config, turns, this.store.memoryDigest(6));
      if (seq !== this.requestSeq) {
        return;
      }
      const picked = splitChoices(answer);
      const parsed = splitEmotion(picked.text);
      const label = resolveEmotion(parsed.text, parsed.emotion);
      const options: string[] = [];
      for (let i = 0; i < picked.choices.length; i++) {
        if (picked.choices[i].length > 0) {
          options.push(picked.choices[i]);
        }
      }
      // 翻页期间新内容藏在截图下面，翻完直接就是完整样子，不逐字显示
      this.flipTo(false, () => {
        if (seq === this.requestSeq) {
          this.commitReply(parsed.text, label, answer);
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

  private commitReply(text: string, label: string, raw: string = ''): void {
    this.typing = false;
    this.replyTag = '';
    this.reply = text;
    this.expr = label;
    this.inner = innerThought(innerKeyOf(label));
    this.store.addMessage('assistant', text, label, this.inner, raw);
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
    if (mode !== 'paper') {
      this.editing = false;
      this.draft = '';
    }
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

  private openOutfitPanel(): void {
    this.showMenu = false;
    this.showOutfit = true;
  }

  private openPersonaPanel(): void {
    this.showMenu = false;
    this.showPersona = true;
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
      title: '清空',
      message: '清空全部对话与记忆？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清空',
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
    this.pendingKey = '';
    this.showMemory = false;
    this.syncWidget();
    this.getUIContext().getPromptAction().showToast({
      message: '已清空'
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
  outfitOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
      .onClick(() => {
        this.showOutfit = false;
      })
      OutfitPanel({
        onClose: () => {
          this.showOutfit = false;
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
        onOutfit: () => {
          this.openOutfitPanel();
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
          personaText: this.config.persona,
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
          onTapHer: () => {
            this.touch();
          },
          onOpenOutfit: () => {
            this.openOutfitPanel();
          },
          onOpenMemory: () => {
            this.openMemoryPanel();
          },
          onOpenSettings: () => {
            this.openSettingsPanel();
          },
          onOpenMenu: () => {
            this.showMenu = true;
          },
          onOpenPersona: () => {
            this.openPersonaPanel();
          }
        })
      } else if (this.mode === 'chibi') {
        ChibiStage({
          charName: this.config.nameChar,
          replyText: this.reply,
          msgTotal: this.msgTotal,
          memTotal: this.memTotal,
          phase: this.phase,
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
            this.touch();
            this.openMode('paper');
          }
        })
      } else {
        BookmarkStage({
          charName: this.config.nameChar,
          replyText: this.reply,
          msgTotal: this.msgTotal,
          onBack: () => {
            this.openMode('paper');
          },
          onChibi: () => {
            this.openMode('chibi');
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
      if (this.showOutfit) {
        this.outfitOverlay()
      }
      if (this.showPersona) {
        this.personaOverlay()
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
