import { common, Want } from '@kit.AbilityKit';
import { formInfo, formProvider } from '@kit.FormKit';
import {
  ChatTurn,
  PET_PINK_DEEP,
  PET_PAPER,
  PetConfig,
  PetMemory,
  ReminderHit,
  createDefaultConfig
} from '../model/PetModels';
import { AiService } from '../service/AiService';
import { guessEmotion, innerThought, localReply, shouldRemember } from '../service/Lines';
import { PetStore } from '../service/PetStore';
import { ReminderService } from '../service/ReminderService';
import { MangaPage } from '../components/MangaPage';
import { ChibiStage } from '../components/ChibiStage';
import { BookmarkStage } from '../components/BookmarkStage';
import { DesktopPanel, MemoryPanel, MenuPanel, OutfitPanel, SettingsPanel } from '../components/Panels';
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
  @State expr: string = 'neutral';
  @State typing: boolean = false;
  @State editing: boolean = false;
  @State draft: string = '';
  @State msgTotal: number = 0;
  @State memTotal: number = 0;
  @State memories: PetMemory[] = [];
  @State phase: number = 0;
  @State showMenu: boolean = false;
  @State showSettings: boolean = false;
  @State showMemory: boolean = false;
  @State showOutfit: boolean = false;
  @State showDesktop: boolean = false;

  private store: PetStore = new PetStore();
  private appContext: common.UIAbilityContext | undefined = undefined;
  private timerId: number = -1;
  private requestSeq: number = 0;
  private lastActive: number = Date.now();
  private startedAt: number = Date.now();
  private lastPoll: number = 0;
  private pendingKey: string = '';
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
      this.greet();
      this.syncWidget();
    } catch (error) {
      this.reply = '第一次见。最上面那一格是我给你留的位置，点一下就能说话。';
    }
    this.ready = true;
  }

  private greet(): void {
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

  private startEdit(): void {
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

  private send(): void {
    const text = this.draft.trim();
    this.editing = false;
    this.draft = '';
    if (text.length === 0) {
      return;
    }
    this.touch();
    this.requestSeq += 1;
    this.yourText = text;
    this.reply = '';
    this.replyTag = '';
    this.inner = '';
    this.typing = true;
    this.store.addMessage('user', text, '');
    if (shouldRemember(text)) {
      this.store.addMemory(text, 'auto');
    }
    this.msgTotal = this.store.getMsgTotal();
    this.memTotal = this.store.getMemoryCount();
    this.memories = this.store.getMemories();
    this.ask(text);
  }

  private async ask(text: string): Promise<void> {
    const seq = this.requestSeq;
    if (this.config.apiKey.trim().length === 0) {
      this.typeReply(localReply(text), seq);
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
      this.typeReply(answer, seq);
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
      this.expr = 'sad';
      this.store.addMessage('assistant', this.reply, 'sad');
      this.msgTotal = this.store.getMsgTotal();
    }
  }

  private typeReply(full: string, seq: number): void {
    let cleaned = full.trim();
    if (cleaned.length === 0) {
      cleaned = '……';
    }
    let index = 0;
    const step = (): void => {
      if (seq !== this.requestSeq) {
        return;
      }
      index = Math.min(cleaned.length, index + 1);
      this.reply = cleaned.substring(0, index);
      if (index < cleaned.length) {
        setTimeout(step, 24);
      } else {
        this.finishReply(cleaned);
      }
    };
    step();
  }

  private finishReply(full: string): void {
    this.typing = false;
    this.reply = full;
    this.expr = guessEmotion(full);
    this.inner = innerThought(this.expr);
    this.store.addMessage('assistant', full, this.expr);
    this.msgTotal = this.store.getMsgTotal();
    this.memTotal = this.store.getMemoryCount();
    this.memories = this.store.getMemories();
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
    this.reply = hit.text;
    this.replyTag = '提醒';
    if (hit.key === 'sleep') {
      this.expr = 'sleepy';
    } else if (hit.key === 'comfort') {
      this.expr = 'think';
    } else {
      this.expr = 'smile';
    }
    this.inner = innerThought(this.expr);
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
    this.memTotal = this.store.getMemoryCount();
    this.showMemory = true;
  }

  private openOutfitPanel(): void {
    this.showMenu = false;
    this.showOutfit = true;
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
    this.expr = 'sad';
    this.typing = false;
    this.editing = false;
    this.draft = '';
    this.msgTotal = 0;
    this.memTotal = 0;
    this.memories = [];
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
        memories: this.memories,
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
          yourText: this.yourText,
          replyText: this.reply,
          replyTag: this.replyTag,
          innerText: this.inner,
          typing: this.typing,
          editing: this.editing,
          draft: this.draft,
          msgTotal: this.msgTotal,
          memTotal: this.memTotal,
          phase: this.phase,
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

      if (this.showSettings) {
        this.settingsOverlay()
      }
      if (this.showMemory) {
        this.memoryOverlay()
      }
      if (this.showOutfit) {
        this.outfitOverlay()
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
  }
}
