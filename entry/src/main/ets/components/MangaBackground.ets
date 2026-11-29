import {
  PET_HALFTONE,
  PET_HEADER_HEIGHT,
  PET_INK,
  PET_NOTE_BG,
  PET_PAPER,
  PET_WEIGHT_HER,
  PET_WEIGHT_NOTE,
  PET_WEIGHT_YOU,
  PET_YOU_BG
} from '../model/PetModels';

const PANEL_INSET: number = 7;
const NOTE_SPLIT_X: number = 0.54;
// 最下方留出的标题条高度：底边线上移这么多，中间放标题图
const BOTTOM_TITLE_HEIGHT: number = 34;

@Component
export struct MangaBackground {
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  @State canvasWidth: number = 0;
  @State canvasHeight: number = 0;
  private drawnWidth: number = 0;
  private drawnHeight: number = 0;

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onReady(() => {
        setTimeout(() => {
          this.draw();
        }, 20);
      })
      .onAreaChange((oldValue: Area, newValue: Area) => {
        const width = Number(newValue.width);
        const height = Number(newValue.height);
        if (width > 0 && height > 0 &&
          (Math.abs(width - this.canvasWidth) > 0.5 || Math.abs(height - this.canvasHeight) > 0.5)) {
          this.canvasWidth = width;
          this.canvasHeight = height;
          setTimeout(() => {
            this.draw();
          }, 10);
        }
      })
  }

  private halftone(x0: number, y0: number, x1: number, y1: number, step: number,
    radius: number, color: string): void {
    const ctx = this.ctx;
    ctx.fillStyle = color;
    for (let y = y0; y < y1; y += step) {
      for (let x = x0; x < x1; x += step) {
        ctx.beginPath();
        ctx.arc(x, y, radius, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  }

  private speedlines(cx: number, cy: number, x0: number, y0: number, x1: number, y1: number): void {
    const ctx = this.ctx;
    ctx.save();
    ctx.beginPath();
    ctx.rect(x0, y0, x1 - x0, y1 - y0);
    ctx.clip();
    ctx.strokeStyle = '#DCD4E0';
    ctx.lineWidth = 1.4;
    const rmax = Math.max(x1 - x0, y1 - y0) * 1.15;
    const base = Math.min(x1 - x0, y1 - y0);
    for (let i = 0; i < 46; i++) {
      const angle = Math.PI * 2 * i / 46 + 0.31;
      const r0 = base * 0.52 + (i * 13) % 46;
      ctx.beginPath();
      ctx.moveTo(cx + r0 * Math.cos(angle), cy + r0 * Math.sin(angle));
      ctx.lineTo(cx + rmax * Math.cos(angle), cy + rmax * Math.sin(angle));
      ctx.stroke();
    }
    ctx.restore();
  }

  private draw(): void {
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w <= 0 || h <= 0) {
      return;
    }
    if (Math.abs(w - this.drawnWidth) < 0.5 && Math.abs(h - this.drawnHeight) < 0.5) {
      return;
    }
    this.drawnWidth = w;
    this.drawnHeight = h;

    const ctx = this.ctx;
    ctx.clearRect(0, 0, w, h);
    ctx.fillStyle = PET_PAPER;
    ctx.fillRect(0, 0, w, h);

    const contentHeight = h - PET_HEADER_HEIGHT;
    const weightSum = PET_WEIGHT_YOU + PET_WEIGHT_HER + PET_WEIGHT_NOTE;
    const youBottom = PET_HEADER_HEIGHT + contentHeight * PET_WEIGHT_YOU / weightSum;
    const herBottom = youBottom + contentHeight * PET_WEIGHT_HER / weightSum;

    ctx.fillStyle = PET_INK;
    ctx.fillRect(0, 0, w, PET_HEADER_HEIGHT);

    ctx.fillStyle = PET_YOU_BG;
    ctx.fillRect(0, PET_HEADER_HEIGHT, w, youBottom - PET_HEADER_HEIGHT);

    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, youBottom, w, herBottom - youBottom);

    const splitX = w * NOTE_SPLIT_X;
    ctx.fillStyle = PET_NOTE_BG;
    ctx.fillRect(0, herBottom, splitX, h - herBottom);
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(splitX, herBottom, w - splitX, h - herBottom);

    // 最下方标题条：整条横贯到页面底边都刷成纸张底色，避免左右和下缘留下杂色
    const innerBottom = h - PANEL_INSET - 8 - BOTTOM_TITLE_HEIGHT;
    ctx.fillStyle = PET_PAPER;
    ctx.fillRect(0, innerBottom, w, h - innerBottom);

    this.halftone(PANEL_INSET + 12, youBottom + 14, w - PANEL_INSET - 12, youBottom + 112,
      11, 1.5, PET_HALFTONE);
    this.speedlines(w / 2 - 18, herBottom - 66, PANEL_INSET, youBottom + 8,
      w - PANEL_INSET, herBottom - 8);

    ctx.fillStyle = '#E9E1EC';
    ctx.beginPath();
    ctx.ellipse(w / 2, herBottom - 8, Math.min(96, w * 0.26), 7, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.strokeStyle = PET_INK;
    ctx.lineWidth = 4;
    ctx.beginPath();
    ctx.moveTo(PANEL_INSET, youBottom);
    ctx.lineTo(w - PANEL_INSET, youBottom);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(PANEL_INSET, herBottom);
    ctx.lineTo(w - PANEL_INSET, herBottom);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(splitX, herBottom);
    ctx.lineTo(splitX, innerBottom);
    ctx.stroke();

    ctx.strokeStyle = PET_INK;
    ctx.lineWidth = 3.6;
    ctx.strokeRect(PANEL_INSET, PET_HEADER_HEIGHT + 8,
      w - PANEL_INSET * 2, h - PET_HEADER_HEIGHT - 16 - BOTTOM_TITLE_HEIGHT);
  }
}

@Component
export struct DotsBackground {
  @Prop showShadow: boolean;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  @State canvasWidth: number = 0;
  @State canvasHeight: number = 0;
  private drawnWidth: number = 0;
  private drawnHeight: number = 0;

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onReady(() => {
        setTimeout(() => {
          this.draw();
        }, 20);
      })
      .onAreaChange((oldValue: Area, newValue: Area) => {
        const width = Number(newValue.width);
        const height = Number(newValue.height);
        if (width > 0 && height > 0 &&
          (Math.abs(width - this.canvasWidth) > 0.5 || Math.abs(height - this.canvasHeight) > 0.5)) {
          this.canvasWidth = width;
          this.canvasHeight = height;
          setTimeout(() => {
            this.draw();
          }, 10);
        }
      })
  }

  private draw(): void {
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w <= 0 || h <= 0) {
      return;
    }
    if (Math.abs(w - this.drawnWidth) < 0.5 && Math.abs(h - this.drawnHeight) < 0.5) {
      return;
    }
    this.drawnWidth = w;
    this.drawnHeight = h;
    const ctx = this.ctx;
    ctx.clearRect(0, 0, w, h);
    ctx.fillStyle = PET_PAPER;
    ctx.fillRect(0, 0, w, h);
    ctx.fillStyle = PET_HALFTONE;
    for (let y = 18; y < h; y += 18) {
      for (let x = 14; x < w; x += 18) {
        ctx.beginPath();
        ctx.arc(x, y, 1.4, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    if (this.showShadow) {
      ctx.fillStyle = '#E8E0EA';
      ctx.beginPath();
      ctx.ellipse(w / 2, h * 0.82, Math.min(120, w * 0.3), 12, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  }
}
