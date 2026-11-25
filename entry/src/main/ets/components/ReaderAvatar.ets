import { PET_INK } from '../model/PetModels';

@Component
export struct ReaderAvatar {
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  build() {
    Canvas(this.ctx)
      .width(58)
      .height(80)
      .onReady(() => {
        this.draw();
      })
  }

  private draw(): void {
    const ctx = this.ctx;
    ctx.clearRect(0, 0, 58, 80);
    ctx.strokeStyle = PET_INK;
    ctx.fillStyle = '#FFFFFF';
    ctx.lineWidth = 2.3;
    ctx.lineCap = 'round';

    ctx.beginPath();
    ctx.moveTo(30, 10);
    ctx.lineTo(36, 3);
    ctx.lineTo(44, 1);
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(28, 23, 15, 0, Math.PI * 2);
    ctx.fill();
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(28, 37);
    ctx.lineTo(28, 41);
    ctx.stroke();

    ctx.beginPath();
    ctx.rect(17, 41, 22, 16);
    ctx.fill();
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(18, 44);
    ctx.lineTo(8, 52);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(38, 44);
    ctx.lineTo(48, 52);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(24, 57);
    ctx.lineTo(24, 69);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(32, 57);
    ctx.lineTo(32, 69);
    ctx.stroke();
  }
}
