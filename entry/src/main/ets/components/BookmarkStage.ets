import {
  PET_GRAY,
  PET_INK,
  PET_INK_SOFT,
  PET_PAPER,
  PET_SURFACE
} from '../model/PetModels';
import { DotsBackground } from './MangaBackground';

@Component
struct BookmarkCard {
  @Prop slot: number;
  @Prop offsetPx: number;
  @Prop chapterText: string;
  @Prop showChapter: boolean;
  onTap: () => void = () => {
  };

  private cardImage(): Resource {
    if (this.slot === 1) {
      return $r('app.media.bookmark_card2');
    }
    if (this.slot === 2) {
      return $r('app.media.bookmark_card3');
    }
    if (this.slot === 3) {
      return $r('app.media.bookmark_card4');
    }
    if (this.slot === 4) {
      return $r('app.media.bookmark_card5');
    }
    return $r('app.media.bookmark_card');
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image(this.cardImage())
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      if (this.showChapter && this.chapterText.length > 0) {
        Text(this.chapterText)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .lineHeight(18)
          .maxLines(3)
          .textAlign(TextAlign.Center)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .padding({ left: 10, right: 10 })
          .margin({ bottom: 56 })
          .textShadow({ radius: 4, color: '#99000000', offsetX: 0, offsetY: 1 })
      }
    }
    .width(152)
    .height('72%')
    .offset({ x: this.offsetPx, y: this.offsetPx })
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(6)
    .clip(true)
    .shadow({ radius: 18, color: '#33000000', offsetX: 0, offsetY: 8 })
    .onClick(() => {
      this.onTap();
    })
  }
}

@Component
export struct BookmarkStage {
  @State expanded: boolean = false;
  @Prop chapters: string[];
  onOpenRound: (slot: number) => void = () => {
  };
  onBack: () => void = () => {
  };
  onMenu: () => void = () => {
  };
  // 点底部标题图：防社死退出
  onPanic: () => void = () => {
  };
  private allSlots: number[] = [0, 1, 2, 3, 4];
  private stackOrder: number[] = [4, 3, 2, 1, 0];

  // 叠放时按槽位对称错开，整组左右居中
  private stackOffset(slot: number): number {
    return (slot - 2) * 8;
  }

  private toggleExpanded(value: boolean): void {
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.expanded = value;
    });
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      DotsBackground({ showShadow: false })
      Column() {
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#33000000')

      Row() {
        Column() {
          Text('在这里查看你的书签\n点击书签前往书签所在的页面')
            .fontSize(13)
            .fontColor(PET_INK_SOFT)
            .lineHeight(21)
            .maxLines(4)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .justifyContent(FlexAlign.Center)
        .layoutWeight(1)
        .height('100%')
        .padding({ left: 22, right: 12 })
        .onClick(() => {
          // 展开状态下点空白处收回
          if (this.expanded) {
            this.toggleExpanded(false);
          }
        })

        if (!this.expanded) {
          // 叠放：五张书签错开一点，点一下展开
          Stack({ alignContent: Alignment.Center }) {
            ForEach(this.stackOrder, (slot: number) => {
              BookmarkCard({
                slot: slot,
                offsetPx: this.stackOffset(slot),
                chapterText: '',
                showChapter: false,
                onTap: () => {
                  this.toggleExpanded(true);
                }
              })
            }, (slot: number): string => slot.toString())
          }
          .width(184)
          .height('100%')
          .margin({ right: 10 })
          .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
            .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 })))
          .onClick(() => {
            this.toggleExpanded(true);
          })
        } else {
          // 展开：横向排列，可左右滑动，点某张前往对应页面
          Scroll() {
            Row({ space: 12 }) {
              ForEach(this.allSlots, (slot: number) => {
                BookmarkCard({
                  slot: slot,
                  offsetPx: 0,
                  chapterText: this.chapters.length > slot ? this.chapters[slot] : '',
                  showChapter: true,
                  onTap: () => {
                    this.onOpenRound(slot);
                  }
                })
              }, (slot: number): string => slot.toString())
            }
            .height('100%')
            .padding({ left: 2, right: 2 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .layoutWeight(1)
          .height('100%')
          .margin({ right: 8 })
          .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
            .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 })))
        }
      }
      .width('100%')
      .height('100%')
      .padding({ top: 54 })

      // 顶部栏和小人、我的保持一致
      Row() {
        Text('书签')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Text('· 收藏的话')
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
      .position({ x: 0, y: 0 })

      // 最下方中间：和漫画页一致的标题图，也是防社死开关
      Image($r('app.media.title_mygo'))
        .width('100%')
        .height(26)
        .objectFit(ImageFit.Contain)
        .margin({ bottom: 6 })
        .onClick(() => {
          this.onPanic();
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PET_PAPER)
  }
}
