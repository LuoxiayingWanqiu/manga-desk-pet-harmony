import { common } from '@kit.AbilityKit';
import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';

// 飞踢前摇的实际时长（毫秒），用来衔接后面那声受击
const WINDUP_MS: number = 2520;

const HIT2: string = 'hit2.wav';
const CRY: string = 'cry.wav';
const WINDUP: string = 'windup.m4a';
const HIT: string = 'hit.wav';
const BGM: string = 'bgm.wav';

// 小人界面的音效：一次只响一组，GIF 结束时由调用方 stopAll 掐断
export class Sfx {
  private pool: media.SoundPool | undefined = undefined;
  private ids: Map<string, number> = new Map<string, number>();
  private streamId: number = -1;
  private seq: number = 0;
  private timerId: number = -1;

  async init(context: common.Context): Promise<void> {
    if (this.pool !== undefined) {
      return;
    }
    try {
      const info: audio.AudioRendererInfo = {
        usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
        rendererFlags: 0
      };
      const pool = await media.createSoundPool(4, info);
      const files: string[] = [HIT2, CRY, WINDUP, HIT, BGM];
      for (let i = 0; i < files.length; i++) {
        const path = 'sfx/' + files[i];
        const fd = await context.resourceManager.getRawFd(path);
        const soundId = await pool.load(fd.fd, fd.offset, fd.length);
        this.ids.set(files[i], soundId);
        await context.resourceManager.closeRawFd(path);
      }
      this.pool = pool;
      console.info('[pet][sfx] ready');
    } catch (error) {
      console.info('[pet][sfx] init failed');
    }
  }

  // 按反应类型选音效：飞踢是前摇接受击，其余单条
  playFor(reaction: string): void {
    this.stopAll();
    if (reaction === 'cry') {
      this.start(CRY);
      return;
    }
    if (reaction === 'wiggle') {
      this.start(BGM);
      return;
    }
    if (reaction === 'fly') {
      this.start(WINDUP);
      const token = this.seq;
      this.timerId = setTimeout(() => {
        this.timerId = -1;
        if (token !== this.seq) {
          return;
        }
        this.start(HIT);
      }, WINDUP_MS);
      return;
    }
    // 只有戳她这一种反应配受击音，其他地方默认静音
    if (reaction === 'kick') {
      this.start(HIT2);
    }
  }

  stopAll(): void {
    this.seq += 1;
    if (this.timerId >= 0) {
      clearTimeout(this.timerId);
      this.timerId = -1;
    }
    if (this.pool !== undefined && this.streamId >= 0) {
      const stream = this.streamId;
      this.streamId = -1;
      this.pool.stop(stream).catch(() => {
      });
    }
  }

  async release(): Promise<void> {
    this.stopAll();
    const pool = this.pool;
    this.pool = undefined;
    this.ids.clear();
    if (pool !== undefined) {
      try {
        await pool.release();
      } catch (error) {
      }
    }
  }

  private start(file: string): void {
    if (this.pool === undefined) {
      return;
    }
    const soundId = this.ids.get(file);
    if (soundId === undefined) {
      return;
    }
    if (this.streamId >= 0) {
      const old = this.streamId;
      this.streamId = -1;
      this.pool.stop(old).catch(() => {
      });
    }
    this.pool.play(soundId).then((stream: number) => {
      this.streamId = stream;
    }).catch(() => {
    });
  }
}
