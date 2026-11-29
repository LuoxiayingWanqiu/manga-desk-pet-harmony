import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ChatTurn } from '../model/PetModels';
import { AiService } from '../service/AiService';
import { splitChoices } from '../service/Choices';
import {
  resolveEmotion,
  resolvePenguin,
  splitEmotion,
  splitInner,
  splitPenguin,
  splitTitle
} from '../service/Emotions';
import { shouldRemember } from '../service/Lines';
import { PetStore } from '../service/PetStore';
import { nextStageIndex, storyInstruction } from '../service/Story';
import { WidgetBridge, WidgetExchange, WidgetPayload } from '../service/WidgetBridge';

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const rawId = want.parameters?.[formInfo.FormParam.IDENTITY_KEY] ??
      want.parameters?.['ohos.extra.param.key.form_identity'];
    if (typeof rawId === 'string') {
      WidgetBridge.addFormId(this.context, rawId);
      hilog.info(0x0000, 'petform', 'onAddForm id=' + rawId);
    } else {
      hilog.error(0x0000, 'petform', 'onAddForm without form id');
    }
    const payload = WidgetBridge.readPayload(this.context);
    return WidgetBridge.toFormData(payload);
  }

  onUpdateForm(formId: string): void {
    const payload = WidgetBridge.readPayload(this.context);
    formProvider.updateForm(formId, WidgetBridge.toFormData(payload)).catch(() => {
    });
  }

  onRemoveForm(formId: string): void {
    WidgetBridge.removeFormId(this.context, formId);
  }

  // 卡片上的交互：只有切换模式，或者点选项直接说话
  onFormEvent(formId: string, message: string): void {
    // 顺手把 id 记下来，补上 onAddForm 可能漏掉的
    WidgetBridge.addFormId(this.context, formId);
    let params: Record<string, string> = {};
    try {
      params = JSON.parse(message) as Record<string, string>;
    } catch (error) {
      return;
    }
    const text = params['pet_input'] ?? '';
    const modeRaw = params['pet_mode'] ?? '';
    const mode = modeRaw === 'chibi' ? 'chibi' : 'paper';
    // 卡片上点了防社死：把卡片收成未启动的样子
    if ((params['pet_panic'] ?? '') === '1') {
      const hidden = WidgetBridge.readPayload(this.context);
      hidden.alive = false;
      this.applyPayload(formId, hidden);
      return;
    }
    if (text.length > 0) {
      this.handleCardInput(formId, text, mode);
      return;
    }
    if (modeRaw === 'paper' || modeRaw === 'chibi') {
      const payload = WidgetBridge.readPayload(this.context);
      payload.mode = mode;
      WidgetBridge.writePayload(this.context, payload);
      formProvider.updateForm(formId, WidgetBridge.toFormData(payload)).catch(() => {
      });
    }
  }

  // 刷新卡片：优先直接刷触发这张卡，再顺带刷其它卡片
  private applyPayload(formId: string, payload: WidgetPayload): void {
    WidgetBridge.writePayload(this.context, payload);
    formProvider.updateForm(formId, WidgetBridge.toFormData(payload)).catch((error: Error) => {
      hilog.error(0x0000, 'petform', 'updateForm failed: ' + error.message);
    });
    WidgetBridge.updateForms(this.context, payload);
  }

  // 在卡片上直接完成一轮对话，不打开应用
  private async handleCardInput(formId: string, text: string, mode: string): Promise<void> {
    hilog.info(0x0000, 'petform', 'card input: ' + text);
    const store = new PetStore();
    try {
      await store.init(this.context);
    } catch (error) {
      hilog.error(0x0000, 'petform', 'store init failed');
    }
    const config = store.getConfig();
    hilog.info(0x0000, 'petform', 'key_len=' + config.apiKey.length.toString());
    if (config.apiKey.trim().length === 0) {
      const failed = WidgetBridge.readPayload(this.context);
      failed.bubble = '（还没有 API Key，去设置里填一个）';
      this.applyPayload(formId, failed);
      return;
    }

    // 先在卡片上显示等待
    const waiting = WidgetBridge.readPayload(this.context);
    waiting.bubble = '……';
    waiting.mode = mode;
    waiting.updated = Date.now();
    this.applyPayload(formId, waiting);

    store.addMessage('user', text, '');
    if (shouldRemember(text)) {
      store.addMemory(text, 'auto');
    }
    const stage = store.getStoryStage();
    const chapter = store.getRounds().length;
    const nextStage = nextStageIndex(stage, chapter, text);
    if (nextStage !== stage) {
      store.setStoryStage(nextStage);
    }

    // 组成本次请求的历史
    const turns = store.recentTurns(8);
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

    // 「我的」资料作为独立字段
    const me = store.getMeInfo();
    const meBits: string[] = [];
    if (me.nickname.length > 0) {
      meBits.push('昵称「' + me.nickname + '」');
    }
    if (me.school.length > 0) {
      meBits.push('学校「' + me.school + '」');
    }
    if (me.birthday.length > 0) {
      meBits.push('生日「' + me.birthday + '」');
    }
    let profile = '';
    if (meBits.length > 0) {
      profile = '对方资料：' + meBits.join('，') + '。请自然记住，不要生硬复述。';
    }

    try {
      const persona = store.personaFor(mode);
      const answer = await AiService.ask(config, turns, store.memoryDigest(6),
        storyInstruction(nextStage), persona, profile);
      const picked = splitChoices(answer);
      const titleParsed = splitTitle(picked.text);
      const innerParsed = splitInner(titleParsed.text);
      const parsed = splitEmotion(innerParsed.text);
      const penguinParsed = splitPenguin(parsed.text);
      let body = penguinParsed.text;
      if (body.length === 0) {
        body = '……';
      }
      const label = resolveEmotion(body, parsed.emotion);
      const penguinKey = resolvePenguin(body, penguinParsed.penguin);
      store.addMessage('assistant', body, label, innerParsed.inner, answer, titleParsed.title);

      // 主回复没带齐三个选项时，单独补一次
      const slot: string[] = ['', '', ''];
      for (let i = 0; i < 3; i++) {
        slot[i] = picked.choices[i];
      }
      if (slot[0].length === 0 || slot[1].length === 0 || slot[2].length === 0) {
        try {
          const extra = await AiService.suggestChoices(config, turns);
          const extraPicked = splitChoices(extra);
          for (let i = 0; i < 3; i++) {
            if (slot[i].length === 0) {
              slot[i] = extraPicked.choices[i];
            }
          }
        } catch (error) {
        }
      }
      // 模型两次都没给全时兜底，保证卡片上永远有三个可点的选项
      const spare: string[] = ['嗯。', '继续说。', '为什么？'];
      for (let i = 0; i < 3; i++) {
        if (slot[i].length === 0) {
          slot[i] = spare[i];
        }
      }
      const picks: string[] = [];
      for (let i = 0; i < 3; i++) {
        if (slot[i].length > 0) {
          picks.push(slot[i]);
        }
      }
      store.setLastChoices(picks);

      const total = store.getRounds().length;
      let countText = '第 ' + total.toString() + ' 话';
      if (titleParsed.title.length > 0) {
        countText = countText + '　' + titleParsed.title;
      }
      const payload: WidgetPayload = {
        name: config.nameChar,
        count: countText,
        bubble: body,
        expr: label,
        c1: slot[0],
        c2: slot[1],
        c3: slot[2],
        mode: mode,
        penguin: penguinKey,
        alive: waiting.alive,
        updated: Date.now()
      };
      // 这一轮先寄存在共享存储里，应用回到前台时收进正式存档
      const exchange: WidgetExchange = {
        user: text,
        reply: body,
        label: label,
        inner: innerParsed.inner,
        title: titleParsed.title,
        raw: answer,
        c1: slot[0],
        c2: slot[1],
        c3: slot[2],
        penguin: penguinKey,
        stage: nextStage
      };
      WidgetBridge.writePendingExchange(this.context, exchange);
      this.applyPayload(formId, payload);
      hilog.info(0x0000, 'petform', 'card round done: ' + countText);
    } catch (error) {
      const failed = WidgetBridge.readPayload(this.context);
      failed.bubble = '（连不上模型：' + (error instanceof Error ? error.message : '网络错误') + '）';
      this.applyPayload(formId, failed);
      hilog.error(0x0000, 'petform', 'card round failed: ' +
        (error instanceof Error ? error.message : 'unknown'));
    }
  }
}
