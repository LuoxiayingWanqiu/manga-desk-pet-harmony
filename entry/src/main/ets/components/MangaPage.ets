import {
  PET_GRAY,
  PET_HEADER_HEIGHT,
  PET_INK,
  PET_INK_SOFT,
  PET_PAPER,
  PET_PINK_DEEP,
  PET_WEIGHT_HER,
  PET_WEIGHT_NOTE,
  PET_WEIGHT_YOU
} from '../model/PetModels';
import { MangaBackground } from './MangaBackground';
import { ReaderAvatar } from './ReaderAvatar';

@Component
export struct MangaPage {
  @Prop userName: string;
  @Prop charName: string;
  @Prop yourText: string;
  @Prop replyText: string;
  @Prop replyTag: string;
  @Prop innerText: string;
  @Prop typing: boolean;
  @Prop editing: boolean;
  @Prop draft: string;
  @Prop msgTotal: number;
  @Prop memTotal: number;
  @Prop phase: number;
  @Prop personaText: string;
  @Prop emotion: string;
  @Prop showHistory: boolean;
  @Prop choices: string[];
  onPickChoice: (text: string) => void = () => {
  };
  onBackLatest: () => void = () => {
  };
  onTapYou: () => void = () => {
  };
  onDraftChange: (value: string) => void = () => {
  };
  onSend: () => void = () => {
  };
  onCancelEdit: () => void = () => {
  };
  onTapHer: () => void = () => {
  };
  onOpenOutfit: () => void = () => {
  };
  onOpenMemory: () => void = () => {
  };
  onOpenSettings: () => void = () => {
  };
  onOpenMenu: () => void = () => {
  };
  onOpenPersona: () => void = () => {
  };

  private breathScaleX(): number {
    return 1 + 0.004 * Math.sin(this.phase);
  }

  private breathScaleY(): number {
    return 1 + 0.009 * Math.sin(this.phase);
  }

  private bobOffset(): number {
    return 1.6 * Math.sin(this.phase);
  }

  private faceImage(): Resource {
    if (this.emotion === '开心') {
      return $r('app.media.happy');
    }
    if (this.emotion === '害羞') {
      return $r('app.media.shy');
    }
    if (this.emotion === '喜欢') {
      return $r('app.media.like');
    }
    if (this.emotion === '可爱') {
      return $r('app.media.cute');
    }
    if (this.emotion === '呼喊') {
      return $r('app.media.shout');
    }
    if (this.emotion === '严肃') {
      return $r('app.media.serious');
    }
    if (this.emotion === '沉思') {
      return $r('app.media.think');
    }
    return $r('app.media.cold');
  }

  private replyDisplay(): string {
    let base = this.replyText;
    if (base.length === 0 && this.typing) {
      base = '…';
    }
    if (this.typing) {
      return base + '▌';
    }
    return base;
  }

  private innerDisplay(): string {
    if (this.innerText.length === 0) {
      return '（……还在想刚才的话。）';
    }
    return this.innerText;
  }

  build() {
    Stack() {
      MangaBackground()
      Column() {
        Row() {
          Text('第 1 话　第一次见面')
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .layoutWeight(1)
          Text('换装')
            .fontSize(10)
            .fontColor('#E2DCE4')
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .onClick(() => {
              this.onOpenOutfit();
            })
          Text('记忆')
            .fontSize(10)
            .fontColor('#E2DCE4')
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .onClick(() => {
              this.onOpenMemory();
            })
          Text('设置')
            .fontSize(10)
            .fontColor('#E2DCE4')
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .onClick(() => {
              this.onOpenSettings();
            })
          Text('≡')
            .fontSize(14)
            .fontColor('#FFFFFF')
            .padding({ left: 6, right: 4, top: 2, bottom: 2 })
            .onClick(() => {
              this.onOpenMenu();
            })
        }
        .width('100%')
        .height(PET_HEADER_HEIGHT)
        .padding({ left: 12, right: 8 })
        .backgroundColor(PET_INK)

        Row() {
          ReaderAvatar()
          Stack({ alignContent: Alignment.Start }) {
            Polygon({ width: 16, height: 18 })
              .points([[16, 0], [16, 18], [0, 9]])
              .fill('#FFFFFF')
              .stroke(PET_INK)
              .strokeWidth(2)
              .position({ x: -10, y: 24 })
            Column() {
              if (this.editing) {
                Row() {
                  TextInput({ text: this.draft, placeholder: '说点什么…' })
                    .id('pet_chat_input')
                    .layoutWeight(1)
                    .height(38)
                    .fontSize(14)
                    .fontColor(PET_INK)
                    .placeholderColor('#B27896')
                    .caretColor(PET_PINK_DEEP)
                    .backgroundColor(Color.Transparent)
                    .padding(0)
                    .enterKeyType(EnterKeyType.Send)
                    .onChange((value: string) => {
                      this.onDraftChange(value);
                    })
                    .onSubmit(() => {
                      this.onSend();
                    })
                  Text('取消')
                    .fontSize(11)
                    .fontColor(PET_GRAY)
                    .padding({ left: 6, right: 4, top: 6, bottom: 6 })
                    .onClick(() => {
                      this.onCancelEdit();
                    })
                  Text('发送')
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(PET_PINK_DEEP)
                    .padding({ left: 8, right: 4, top: 6, bottom: 6 })
                    .onClick(() => {
                      this.onSend();
                    })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                Text('键盘发送 · 点取消退出')
                  .fontSize(8)
                  .fontColor('#C61870')
                  .margin({ top: 3 })
              } else if (this.yourText.length > 0) {
                Text(this.yourText)
                  .fontSize(14)
                  .fontColor(PET_INK)
                  .lineHeight(21)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              } else {
                Text('点这里说点什么…')
                  .fontSize(13)
                  .fontColor('#B27896')
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            .padding({ left: 13, right: 12, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .border({ width: 2.5, color: PET_INK })
            .borderRadius(16)
            .onClick(() => {
              if (!this.editing) {
                this.onTapYou();
              }
            })
          }
          .layoutWeight(1)
          .margin({ left: 18 })
        }
        .width('100%')
        .layoutWeight(PET_WEIGHT_YOU)
        .padding({ left: 26, right: 12, top: 12, bottom: 8 })
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          if (!this.editing) {
            this.onTapYou();
          }
        })

        Stack({ alignContent: Alignment.Bottom }) {
          Stack() {
            Image(this.faceImage())
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Contain)
          }
          .width('100%')
          .aspectRatio(1.563)
          .scale({
            x: this.breathScaleX() * 1.5,
            y: this.breathScaleY() * 1.5,
            centerX: '50%',
            centerY: '100%'
          })
          .translate({ y: this.bobOffset() })
          .align(Alignment.Bottom)
          .onClick(() => {
            this.onTapHer();
          })

          Column() {
          }
          .width('100%')
          .height(46)
          .linearGradient({
            angle: 180,
            colors: [['#00FAF7FA', 0.0], ['#FAF7FA', 0.95]]
          })
          .align(Alignment.Bottom)
          .hitTestBehavior(HitTestMode.None)

          Row() {
            Text(this.charName)
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(PET_INK)
          }
          .backgroundColor('#F2FCF9FB')
          .borderRadius(4)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .position({ x: 14, y: 12 })

          if (this.replyText.length > 0 || this.typing) {
            Stack({ alignContent: Alignment.TopEnd }) {
              Column({ space: 0 }) {
              Column() {
                if (this.replyTag.length > 0) {
                  Row() {
                    Text(this.replyTag)
                      .fontSize(8)
                      .fontColor('#FFFFFF')
                  }
                  .backgroundColor(PET_INK)
                  .borderRadius(3)
                  .padding({ left: 6, right: 6, top: 1, bottom: 2 })
                  .margin({ bottom: 5 })
                }
                Text(this.replyDisplay())
                  .fontSize(13)
                  .fontColor(PET_INK)
                  .lineHeight(19)
                  .maxLines(4)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .padding({ left: 11, right: 11, top: 9, bottom: 9 })
              .backgroundColor('#FFFFFF')
              .border({ width: 2.5, color: PET_INK })
              .borderRadius(15)
              .onClick(() => {
                this.onTapHer();
              })
              Row() {
                Polygon({ width: 20, height: 14 })
                  .points([[0, 0], [20, 0], [4, 14]])
                  .fill('#FFFFFF')
                  .stroke(PET_INK)
                  .strokeWidth(2)
                  .margin({ left: 26 })
              }
              }
              .alignItems(HorizontalAlign.Start)
              .constraintSize({ maxWidth: '64%' })
              .margin({ top: 48, right: 12 })
            }
            .width('100%')
            .height('100%')
            .hitTestBehavior(HitTestMode.Transparent)
          }

          if (this.showHistory) {
            Stack({ alignContent: Alignment.End }) {
              Text('›')
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor(PET_INK)
                .textAlign(TextAlign.Center)
                .width(34)
                .height(34)
                .backgroundColor('#F2FFFFFF')
                .border({ width: 2, color: PET_INK })
                .borderRadius(17)
                .margin({ right: 8 })
                .onClick(() => {
                  this.onBackLatest();
                })
            }
            .width('100%')
            .height('100%')
            .hitTestBehavior(HitTestMode.Transparent)
          }

          if (!this.showHistory && this.choices.length > 0) {
            Stack({ alignContent: Alignment.BottomEnd }) {
              Column({ space: 4 }) {
                ForEach(this.choices, (item: string, index: number) => {
                  Text(item)
                    .fontSize(9)
                    .fontColor(Color.White)
                    .backgroundColor(PET_INK)
                    .borderRadius(4)
                    .padding({ left: 7, right: 7, top: 4, bottom: 4 })
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .constraintSize({ maxWidth: 150 })
                    .onClick(() => {
                      this.onPickChoice(item);
                    })
                }, (item: string, index: number) => index.toString() + '_' + item)
              }
              .alignItems(HorizontalAlign.End)
              .margin({ right: 8, bottom: 10 })
            }
            .width('100%')
            .height('100%')
            .hitTestBehavior(HitTestMode.Transparent)
          }
        }
        .width('100%')
        .layoutWeight(PET_WEIGHT_HER)
        .clip(true)

        Row() {
          Column({ space: 3 }) {
            Row() {
              Text('性格')
                .fontSize(9)
                .fontWeight(FontWeight.Bold)
                .fontColor(PET_GRAY)
              Blank()
              Text('修改')
                .fontSize(9)
                .fontColor(PET_PINK_DEEP)
            }
            .width('100%')

            Text(this.personaText.length > 0 ? this.personaText : '（点这里写下她是个什么样的人）')
              .fontSize(10)
              .fontColor(PET_INK_SOFT)
              .lineHeight(14)
              .maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')

            Text('第 ' + this.msgTotal.toString() + ' 次对话 · 记得 ' +
              this.memTotal.toString() + ' 件事')
              .fontSize(8)
              .fontColor(PET_GRAY)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
          .width('54%')
          .height('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 13, right: 8, top: 9, bottom: 6 })
          .onClick(() => {
            this.onOpenPersona();
          })

          Stack({ alignContent: Alignment.Center }) {
            Column() {
              Text(this.innerDisplay())
                .fontSize(9)
                .fontColor(PET_INK)
                .lineHeight(13)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .textAlign(TextAlign.Center)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
            .padding({ left: 12, right: 12, top: 18, bottom: 8 })

            Row() {
              Text('内心')
                .fontSize(8)
                .fontWeight(FontWeight.Bold)
                .fontColor(PET_INK)
            }
            .backgroundColor('#F2FCF9FB')
            .borderRadius(3)
            .padding({ left: 5, right: 5, top: 1, bottom: 1 })
            .position({ x: 7, y: 6 })
          }
          .width('46%')
          .height('100%')
          .clip(true)
        }
        .width('100%')
        .layoutWeight(PET_WEIGHT_NOTE)
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PET_PAPER)
  }
}
