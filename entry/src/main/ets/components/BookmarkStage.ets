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
export struct BookmarkStage {
  @Prop charName: string;
  @Prop replyText: string;
  @Prop msgTotal: number;
  onBack: () => void = () => {
  };
  onChibi: () => void = () => {
  };
  onMenu: () => void = () => {
  };

  private subtitle(): string {
    if (this.replyText.length > 0) {
      return this.replyText;
    }
    return '轻点书签，展开漫画。';
  }

  build() {
    Stack() {
      DotsBackground({ showShadow: false })
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#33000000')

      Row() {
        Column({ space: 6 }) {
          Text('书签形态')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(PET_INK)
          Text('贴在屏幕边上，\n只露出侧脸。')
            .fontSize(11)
            .fontColor(PET_INK_SOFT)
            .lineHeight(18)
          Text('轻点书签回漫画')
            .fontSize(10)
            .fontColor(PET_GRAY)
            .margin({ top: 12 })
          Text('切回小人')
            .fontSize(11)
            .fontColor(PET_PINK_DEEP)
            .margin({ top: 4 })
            .onClick(() => {
              this.onChibi();
            })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .padding({ left: 22, right: 8 })

        Stack({ alignContent: Alignment.Top }) {
          Column() {
            Image($r('app.media.head'))
              .width('100%')
              .height('42%')
              .objectFit(ImageFit.Cover)
            Column({ space: 4 }) {
              Text(this.charName)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(PET_INK)
              Text('第 ' + this.msgTotal.toString() + ' 次对话')
                .fontSize(9)
                .fontColor(PET_GRAY)
              Text(this.subtitle())
                .fontSize(11)
                .fontColor(PET_INK_SOFT)
                .lineHeight(17)
                .maxLines(5)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 8 })
              Blank()
              Text('轻点展开')
                .fontSize(9)
                .fontColor(PET_PINK_DEEP)
            }
            .width('100%')
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            .padding({ left: 12, right: 18, top: 10, bottom: 12 })
          }
          .width('100%')
          .height('100%')

          Column() {
          }
          .width(7)
          .height('62%')
          .backgroundColor(PET_PINK_DEEP)
          .borderRadius(4)
          .position({ x: 132, y: 64 })
        }
        .width(152)
        .height('72%')
        .margin({ right: 14 })
        .backgroundColor(PET_SURFACE)
        .border({ width: 3, color: PET_INK })
        .borderRadius(18)
        .clip(true)
        .shadow({ radius: 18, color: '#33000000', offsetX: 0, offsetY: 8 })
        .onClick(() => {
          this.onBack();
        })
      }
      .width('100%')
      .height('100%')
      .padding({ top: 8 })

      Row() {
        Text('‹ 漫画')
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
          .margin({ left: 10 })
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .onClick(() => {
            this.onMenu();
          })
      }
      .position({ x: 16, y: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PET_PAPER)
  }
}
