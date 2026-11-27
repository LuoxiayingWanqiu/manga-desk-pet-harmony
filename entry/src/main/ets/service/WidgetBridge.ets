import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';

export interface WidgetPayload {
  name: string;
  count: string;
  bubble: string;
  updated: number;
}

const SHARED_NAME: string = 'manga_desk_pet_shared';
const KEY_PAYLOAD: string = 'widget_payload';
const KEY_FORMS: string = 'form_ids';

function defaultPayload(): WidgetPayload {
  const payload: WidgetPayload = {
    name: '高松灯',
    count: '第一次见面',
    bubble: '点我，跟你说说话。',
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
    updated: typeof raw.updated === 'number' ? raw.updated : 0
  };
  return payload;
}

export class WidgetBridge {
  static openStore(context: common.Context): preferences.Preferences | undefined {
    try {
      const options: preferences.Options = {
        name: SHARED_NAME
      };
      try {
        if (preferences.isStorageTypeSupported(preferences.StorageType.GSKV)) {
          options.storageType = preferences.StorageType.GSKV;
        }
      } catch (error) {
      }
      return preferences.getPreferencesSync(context, options);
    } catch (error) {
      return undefined;
    }
  }

  static readPayload(context: common.Context): WidgetPayload {
    const store = WidgetBridge.openStore(context);
    if (store === undefined) {
      return defaultPayload();
    }
    try {
      const raw = store.getSync(KEY_PAYLOAD, '');
      if (typeof raw !== 'string' || raw.length === 0) {
        return defaultPayload();
      }
      const parsed = JSON.parse(raw) as WidgetPayload;
      return normalizePayload(parsed);
    } catch (error) {
      return defaultPayload();
    }
  }

  static writePayload(context: common.Context, payload: WidgetPayload): void {
    const store = WidgetBridge.openStore(context);
    if (store === undefined) {
      return;
    }
    try {
      store.putSync(KEY_PAYLOAD, JSON.stringify(payload));
      store.flush().catch(() => {
      });
    } catch (error) {
    }
  }

  static readFormIds(context: common.Context): string[] {
    const store = WidgetBridge.openStore(context);
    if (store === undefined) {
      return [];
    }
    try {
      const raw = store.getSync(KEY_FORMS, '');
      if (typeof raw !== 'string' || raw.length === 0) {
        return [];
      }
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
    const store = WidgetBridge.openStore(context);
    if (store === undefined) {
      return;
    }
    try {
      store.putSync(KEY_FORMS, JSON.stringify(ids));
      store.flush().catch(() => {
      });
    } catch (error) {
    }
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

  static toFormData(payload: WidgetPayload): formBindingData.FormBindingData {
    const data: Record<string, string> = {
      'name': payload.name,
      'count': payload.count,
      'bubble': payload.bubble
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
