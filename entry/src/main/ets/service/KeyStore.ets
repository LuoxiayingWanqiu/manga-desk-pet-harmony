import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

const KEY_FILE: string = 'api_key.txt';
const MARK_FILE: string = 'api_key.initialized';
const SEED_FILE: string = 'api_key.txt';

// Key 存在应用私有目录 filesDir/api_key.txt。
// 首次启动时若文件不存在，从 rawfile 的种子文件导入一次；导入后打标记，
// 之后用户删除 key 不会被种子重新填回来。
export class KeyStore {
  private static keyPath(context: common.Context): string {
    return context.filesDir + '/' + KEY_FILE;
  }

  private static markPath(context: common.Context): string {
    return context.filesDir + '/' + MARK_FILE;
  }

  private static exists(path: string): boolean {
    try {
      return fs.accessSync(path);
    } catch (error) {
      return false;
    }
  }

  static has(context: common.Context): boolean {
    return KeyStore.exists(KeyStore.keyPath(context));
  }

  private static ensureMark(context: common.Context): void {
    const mark = KeyStore.markPath(context);
    if (KeyStore.exists(mark)) {
      return;
    }
    try {
      const file = fs.openSync(mark, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
      fs.closeSync(file);
    } catch (error) {
    }
  }

  private static write(context: common.Context, value: string): void {
    try {
      const file = fs.openSync(KeyStore.keyPath(context),
        fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, value);
      fs.closeSync(file);
    } catch (error) {
    }
  }

  private static seed(context: common.Context): void {
    if (KeyStore.exists(KeyStore.markPath(context))) {
      return;
    }
    try {
      const data = context.resourceManager.getRawFileContentSync(SEED_FILE);
      const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      const text = decoder.decodeToString(data).trim();
      if (text.length > 0) {
        KeyStore.write(context, text);
      }
    } catch (error) {
    }
    KeyStore.ensureMark(context);
  }

  static load(context: common.Context): string {
    const path = KeyStore.keyPath(context);
    if (!KeyStore.exists(path)) {
      KeyStore.seed(context);
    }
    if (!KeyStore.exists(path)) {
      return '';
    }
    try {
      return fs.readTextSync(path).trim();
    } catch (error) {
      return '';
    }
  }

  static save(context: common.Context, key: string): void {
    const value = key.trim();
    if (value.length === 0) {
      KeyStore.clear(context);
      return;
    }
    KeyStore.write(context, value);
    KeyStore.ensureMark(context);
  }

  static clear(context: common.Context): void {
    try {
      const path = KeyStore.keyPath(context);
      if (KeyStore.exists(path)) {
        fs.unlinkSync(path);
      }
    } catch (error) {
    }
    KeyStore.ensureMark(context);
  }
}
