import { common } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';

// 两个界面各一首背景音乐，循环播放；默认关闭
export class Bgm {
  private players: Map<string, media.AVPlayer> = new Map<string, media.AVPlayer>();
  private ready: Map<string, boolean> = new Map<string, boolean>();
  private mode: string = 'manga';
  private want: boolean = false;

  async init(context: common.Context): Promise<void> {
    await this.load(context, 'manga', 'bgm/manga.mp3');
    await this.load(context, 'chibi', 'bgm/chibi.mp3');
    console.info('[pet][bgm] ready');
  }

  // 切界面时换歌：上一首停，新的一首按当前开关状态决定要不要响
  setMode(mode: string, on: boolean): void {
    this.want = on;
    if (this.mode !== mode) {
      const old = this.players.get(this.mode);
      if (old !== undefined) {
        this.pause(old);
      }
      this.mode = mode;
    }
    const player = this.players.get(mode);
    if (player === undefined) {
      return;
    }
    if (on) {
      // 还没准备好的话，prepared 回调里会接着播
      if (this.ready.get(mode) === true) {
        player.play().catch(() => {
        });
      }
    } else {
      this.pause(player);
    }
  }

  release(): void {
    this.want = false;
    this.players.forEach((player: media.AVPlayer) => {
      player.release().catch(() => {
      });
    });
    this.players.clear();
    this.ready.clear();
  }

  private async load(context: common.Context, mode: string, path: string): Promise<void> {
    try {
      const player = await media.createAVPlayer();
      player.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          player.prepare().catch(() => {
          });
        } else if (state === 'prepared') {
          player.loop = true;
          this.ready.set(mode, true);
          if (this.want && this.mode === mode) {
            player.play().catch(() => {
            });
          }
        }
      });
      player.on('error', () => {
        console.info('[pet][bgm] error ' + mode);
      });
      const fd = await context.resourceManager.getRawFd(path);
      player.fdSrc = {
        fd: fd.fd,
        offset: fd.offset,
        length: fd.length
      };
      this.players.set(mode, player);
    } catch (error) {
      console.info('[pet][bgm] load failed ' + mode);
    }
  }

  private pause(player: media.AVPlayer): void {
    player.pause().catch(() => {
    });
  }
}
