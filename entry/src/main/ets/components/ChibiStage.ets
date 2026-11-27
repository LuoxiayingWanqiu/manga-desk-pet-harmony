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
  @Prop yourText: string;
  @Prop editing: boolean;
  @Prop draft: string;
  @Prop msgTotal: number;
  @Prop memTotal: number;
  @Prop phase: number;
  @Prop reaction: string;
  @Prop penguin: string;
  @State stageH: number = 0;
  private tapGuard: number = 0;
  onStartEdit: () => void = () => {
  };
  onTapBackground: () => void = () => {
  };
  onDraftChange: (value: string) => void = () => {
  };
  onSend: () => void = () => {
  };
  onCancelEdit: () => void = () => {
  };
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

  private penguinHeight(): number {
    // 高度按整屏比例算，约等于原 36%
    return this.stageH > 0 ? this.stageH * 0.3 : 240;
  }

  private penguinBottomGap(): number {
    // 背景灰色椭圆中心在 82% 高处，图底边贴上去
    return this.stageH > 0 ? this.stageH * 0.18 : 144;
  }

  private penguinImage(): Resource {
    if (this.penguin === 'happy') {
      return $r('app.media.penguin_happy');
    }
    if (this.penguin === 'like') {
      return $r('app.media.penguin_like');
    }
    if (this.penguin === 'cute') {
      return $r('app.media.penguin_cute');
    }
    if (this.penguin === 'shout') {
      return $r('app.media.penguin_shout');
    }
    if (this.penguin === 'sad') {
      return $r('app.media.penguin_sad');
    }
    return $r('app.media.penguin_cold');
  }

  private reactionImage(): Resource {
    if (this.reaction === 'cry') {
      return $r('app.media.reaction_cry');
    }
    if (this.reaction === 'fly') {
      return $r('app.media.reaction_flykick');
    }
    if (this.reaction === 'wiggle') {
      return $r('app.media.reaction_wiggle');
    }
    return $r('app.media.reaction_kick');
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
              this.tapGuard = Date.now();
              this.onBack();
            })
          Text('≡')
            .fontSize(15)
            .fontColor(PET_INK)
            .padding({ left: 10, right: 4, top: 4, bottom: 4 })
            .onClick(() => {
              this.tapGuard = Date.now();
              this.onMenu();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 12, top: 12 })

        // 顶部输入框：和漫画界面共用同一份草稿与发送逻辑
        Row() {
          if (this.editing) {
            TextInput({ text: this.draft, placeholder: '说点什么…' })
              .id('pet_chat_input')
              .layoutWeight(1)
              .height(34)
              .fontSize(13)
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
              .padding({ left: 6, right: 4, top: 4, bottom: 4 })
              .onClick(() => {
                this.tapGuard = Date.now();
                this.onCancelEdit();
              })
            Text('发送')
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(PET_PINK_DEEP)
              .padding({ left: 8, right: 2, top: 4, bottom: 4 })
              .onClick(() => {
                this.tapGuard = Date.now();
                this.onSend();
              })
          } else {
            Text(this.yourText.length > 0 ? this.yourText : '点这里说点什么…')
              .fontSize(13)
              .fontColor(this.yourText.length > 0 ? PET_INK : '#B27896')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
        }
        .width('92%')
        .padding({ left: 12, right: 12, top: 9, bottom: 9 })
        .margin({ top: 8 })
        .backgroundColor('#FFFFFF')
        .border({ width: 2, color: PET_INK })
        .borderRadius(13)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.tapGuard = Date.now();
          if (!this.editing) {
            this.onStartEdit();
          }
        })

        Column()
          .width('100%')
          .layoutWeight(1)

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
                this.tapGuard = Date.now();
                this.onBookmark();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 18 })
      }
      .width('100%')
      .height('100%')

      // 气泡和企鹅贴着底部摆放，企鹅底边正好落在背景灰色椭圆上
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

        Stack({ alignContent: Alignment.Bottom }) {
          Image(this.penguinImage())
            .height(this.penguinHeight())
            .constraintSize({ maxWidth: '88%' })
            .objectFit(ImageFit.Contain)
            .scale({ x: this.breathScaleX(), y: this.breathScaleY() })
            .translate({ y: this.bobOffset() })

          if (this.reaction.length > 0) {
            // 反应图按企鹅当前大小盖在它上面，固定尺寸，不挡点击
            Image(this.reactionImage())
              .width(this.penguinHeight())
              .height(this.penguinHeight())
              .objectFit(ImageFit.Contain)
              .hitTestBehavior(HitTestMode.None)
          }
        }
        .onClick(() => {
          this.tapGuard = Date.now();
          this.onTapHer();
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .margin({ bottom: this.penguinBottomGap() })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Bottom)
    .backgroundColor(PET_PAPER)
    .onClick(() => {
      // 输入时或刚点过按钮/企鹅，不算背景点击
      if (this.editing || Date.now() - this.tapGuard < 300) {
        return;
      }
      this.onTapBackground();
    })
    .onAreaChange((oldValue: Area, newValue: Area) => {
      const height = Number(newValue.height);
      if (height > 0 && Math.abs(height - this.stageH) > 0.5) {
        this.stageH = height;
      }
    })
  }
}
