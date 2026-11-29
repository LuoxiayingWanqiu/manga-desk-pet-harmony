import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { formBindingData, formProvider } from '@kit.FormKit';

export interface WidgetPayload {
  name: string;
  count: string;
  bubble: string;
  expr: string;
  c1: string;
  c2: string;
  c3: string;
  mode: string;
  penguin: string;
  // 应用是否还在运行：false 时卡片显示开屏那张图
  alive: boolean;
  updated: number;
}

// 卡片在后台聊完的一轮，等应用回到前台再收进正式存档
export interface WidgetExchange {
  user: string;
  reply: string;
  label: string;
  inner: string;
  title: string;
  raw: string;
  c1: string;
  c2: string;
  c3: string;
  penguin: string;
  stage: number;
}

// 卡片和应用是两个进程，共同数据放在沙箱文件里，避免 preferences 跨进程不互通
const DIR: string = 'widget';
const F_PAYLOAD: string = 'payload.json';
const F_FORMS: string = 'forms.json';
const F_PENDING_INPUT: string = 'pending_input.txt';
const F_PENDING_MODE: string = 'pending_mode.txt';
const F_PENDING_EXCHANGE: string = 'pending_exchange.json';

function defaultPayload(): WidgetPayload {
  const payload: WidgetPayload = {
    name: '高松灯',
    count: '第一次见面',
    bubble: '点我，跟你说说话。',
    expr: '冷淡',
    c1: '',
    c2: '',
    c3: '',
    mode: 'paper',
    penguin: 'cold',
    alive: false,
    updated: 0
  };
  return payload;
}

function normalizePayload(raw: WidgetPayload | undefined): WidgetPayload {
  const base = defaultPayload();
  if (raw === undefined) {
    return base;
  }
  const payload: WidgetPayload = {
    name: typeof raw.name === 'string' && raw.name.length > 0 ? raw.name : base.name,
    count: typeof raw.count === 'string' && raw.count.length > 0 ? raw.count : base.count,
    bubble: typeof raw.bubble === 'string' && raw.bubble.length > 0 ? raw.bubble : base.bubble,
    expr: typeof raw.expr === 'string' && raw.expr.length > 0 ? raw.expr : base.expr,
    c1: typeof raw.c1 === 'string' ? raw.c1 : '',
    c2: typeof raw.c2 === 'string' ? raw.c2 : '',
    c3: typeof raw.c3 === 'string' ? raw.c3 : '',
    mode: raw.mode === 'chibi' ? 'chibi' : 'paper',
    penguin: typeof raw.penguin === 'string' && raw.penguin.length > 0 ? raw.penguin : 'cold',
    alive: typeof raw.alive === 'boolean' ? raw.alive : false,
    updated: typeof raw.updated === 'number' ? raw.updated : 0
  };
  return payload;
}

export class WidgetBridge {
  private static dirPath(context: common.Context): string {
    return context.filesDir + '/' + DIR;
  }

  private static ensureDir(context: common.Context): void {
    const dir = WidgetBridge.dirPath(context);
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir);
      }
    } catch (error) {
    }
  }

  private static readText(context: common.Context, name: string): string {
    try {
      return fs.readTextSync(WidgetBridge.dirPath(context) + '/' + name);
    } catch (error) {
      return '';
    }
  }

  private static writeText(context: common.Context, name: string, value: string): void {
    WidgetBridge.ensureDir(context);
    try {
      const file = fs.openSync(WidgetBridge.dirPath(context) + '/' + name,
        fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, value);
      fs.closeSync(file);
    } catch (error) {
    }
  }

  static readPayload(context: common.Context): WidgetPayload {
    const raw = WidgetBridge.readText(context, F_PAYLOAD);
    if (raw.length === 0) {
      return defaultPayload();
    }
    try {
      return normalizePayload(JSON.parse(raw) as WidgetPayload);
    } catch (error) {
      return defaultPayload();
    }
  }

  static writePayload(context: common.Context, payload: WidgetPayload): void {
    WidgetBridge.writeText(context, F_PAYLOAD, JSON.stringify(payload));
  }

  static readFormIds(context: common.Context): string[] {
    const raw = WidgetBridge.readText(context, F_FORMS);
    if (raw.length === 0) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as string[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      const out: string[] = [];
      for (let i = 0; i < parsed.length; i++) {
        if (typeof parsed[i] === 'string' && parsed[i].length > 0) {
          out.push(parsed[i]);
        }
      }
      return out;
    } catch (error) {
      return [];
    }
  }

  private static saveFormIds(context: common.Context, ids: string[]): void {
    WidgetBridge.writeText(context, F_FORMS, JSON.stringify(ids));
  }

  static addFormId(context: common.Context, formId: string): void {
    if (formId.length === 0) {
      return;
    }
    const ids = WidgetBridge.readFormIds(context);
    for (let i = 0; i < ids.length; i++) {
      if (ids[i] === formId) {
        return;
      }
    }
    ids.push(formId);
    while (ids.length > 20) {
      ids.shift();
    }
    WidgetBridge.saveFormIds(context, ids);
  }

  static removeFormId(context: common.Context, formId: string): void {
    const ids = WidgetBridge.readFormIds(context);
    const next: string[] = [];
    for (let i = 0; i < ids.length; i++) {
      if (ids[i] !== formId) {
        next.push(ids[i]);
      }
    }
    WidgetBridge.saveFormIds(context, next);
  }

  // 卡片上点了选项后，把这句话暂存在这里，应用回到前台时取走
  static writePendingInput(context: common.Context, text: string, mode: string): void {
    WidgetBridge.writeText(context, F_PENDING_INPUT, text);
    WidgetBridge.writeText(context, F_PENDING_MODE, mode);
  }

  static readPendingInput(context: common.Context): string {
    return WidgetBridge.readText(context, F_PENDING_INPUT);
  }

  static readPendingMode(context: common.Context): string {
    return WidgetBridge.readText(context, F_PENDING_MODE);
  }

  static clearPendingInput(context: common.Context): void {
    WidgetBridge.writeText(context, F_PENDING_INPUT, '');
    WidgetBridge.writeText(context, F_PENDING_MODE, '');
  }

  static writePendingExchange(context: common.Context, exchange: WidgetExchange): void {
    WidgetBridge.writeText(context, F_PENDING_EXCHANGE, JSON.stringify(exchange));
  }

  static readPendingExchange(context: common.Context): string {
    return WidgetBridge.readText(context, F_PENDING_EXCHANGE);
  }

  static clearPendingExchange(context: common.Context): void {
    WidgetBridge.writeText(context, F_PENDING_EXCHANGE, '');
  }

  static toFormData(payload: WidgetPayload): formBindingData.FormBindingData {
    const data: Record<string, string> = {
      'name': payload.name,
      'count': payload.count,
      'bubble': payload.bubble,
      'expr': payload.expr,
      'c1': payload.c1,
      'c2': payload.c2,
      'c3': payload.c3,
      'mode': payload.mode,
      'penguin': payload.penguin,
      'alive': payload.alive ? '1' : '0'
    };
    return formBindingData.createFormBindingData(data);
  }

  static updateForms(context: common.Context, payload: WidgetPayload): void {
    const ids = WidgetBridge.readFormIds(context);
    const data = WidgetBridge.toFormData(payload);
    for (let i = 0; i < ids.length; i++) {
      formProvider.updateForm(ids[i], data).catch(() => {
      });
    }
  }
}
