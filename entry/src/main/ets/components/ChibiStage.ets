import {
  PET_GRAY,
  PET_INK,
  PET_INK_SOFT,
  PET_PAPER,
  PET_PINK_DEEP,
  PET_SURFACE
} from '../model/PetModels';
import { DotsBackground } from './MangaBackground';

@Component
export struct ChibiStage {
  @Prop charName: string;
  @Prop replyText: string;
  @Prop msgTotal: number;
  @Prop memTotal: number;
  @Prop phase: number;
  onBack: () => void = () => {
  };
  onBookmark: () => void = () => {
  };
  onMenu: () => void = () => {
  };
  onTapHer: () => void = () => {
  };

  private breathScaleX(): number {
    return 1 + 0.006 * Math.sin(this.phase);
  }

  private breathScaleY(): number {
    return 1 + 0.012 * Math.sin(this.phase);
  }

  private bobOffset(): number {
    return 2.4 * Math.sin(this.phase);
  }

  private bubbleText(): string {
    if (this.replyText.length > 0) {
      return this.replyText;
    }
    return '轻点她，展开漫画。';
  }

  build() {
    Stack() {
      DotsBackground({ showShadow: true })
      Column() {
        Row() {
          Text(this.charName)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(PET_INK)
          Text('· 桌面小人')
            .fontSize(10)
            .fontColor(PET_GRAY)
            .margin({ left: 4 })
          Blank()
          Text('漫画')
            .fontSize(11)
            .fontColor(PET_SURFACE)
            .backgroundColor(PET_INK)
            .borderRadius(12)
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .onClick(() => {
              this.onBack();
            })
          Text('≡')
            .fontSize(15)
            .fontColor(PET_INK)
            .padding({ left: 10, right: 4, top: 4, bottom: 4 })
            .onClick(() => {
              this.onMenu();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 12, top: 12 })

        Column({ space: 6 }) {
          Column({ space: 0 }) {
            Text(this.bubbleText())
              .fontSize(13)
              .fontColor(PET_INK)
              .lineHeight(19)
              .maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .padding({ left: 12, right: 12, top: 9, bottom: 9 })
              .backgroundColor('#FFFFFF')
              .border({ width: 2.5, color: PET_INK })
              .borderRadius(15)
            Polygon({ width: 20, height: 14 })
              .points([[0, 0], [20, 0], [10, 14]])
              .fill('#FFFFFF')
              .stroke(PET_INK)
              .strokeWidth(2)
          }

          Image($r('app.media.body'))
            .height('72%')
            .objectFit(ImageFit.Contain)
            .scale({ x: this.breathScaleX(), y: this.breathScaleY() })
            .translate({ y: this.bobOffset() })
            .onClick(() => {
              this.onTapHer();
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Column({ space: 8 }) {
          Text('第 ' + this.msgTotal.toString() + ' 次对话 · 她记得 ' +
            this.memTotal.toString() + ' 件事')
            .fontSize(10)
            .fontColor(PET_INK_SOFT)
          Row() {
            Text('轻点她回到漫画')
              .fontSize(10)
              .fontColor(PET_GRAY)
            Text('贴到边上')
              .fontSize(11)
              .fontColor(PET_PINK_DEEP)
              .margin({ left: 14 })
              .onClick(() => {
                this.onBookmark();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 18 })
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PET_PAPER)
  }
}
