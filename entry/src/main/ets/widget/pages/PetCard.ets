import { emotionImage } from '../../service/Emotions';

let storage = new LocalStorage();

const C_INK: string = '#1A161C';
const C_PINK: string = '#D61E7A';
const C_PAPER: string = '#FCF9FB';

@Entry(storage)
@Component
struct PetCard {
  @LocalStorageProp('name') petName: string = '高松灯';
  @LocalStorageProp('bubble') @Watch('onBubbleChanged') savedBubble: string = '点我，跟你说说话。';
  @LocalStorageProp('expr') petExpr: string = '冷淡';
  @LocalStorageProp('c1') choice1: string = '';
  @LocalStorageProp('c2') choice2: string = '';
  @LocalStorageProp('c3') choice3: string = '';
  @LocalStorageProp('mode') widgetMode: string = 'paper';
  @LocalStorageProp('penguin') penguinKey: string = 'cold';
  // 应用是否在前台；不在时卡片显示开屏那张图
  @LocalStorageProp('alive') @Watch('onAliveChanged') petAlive: string = '0';
  // 卡片自己先切，不等系统回传，点一下立刻换样子
  @State localMode: string = '';
  // 点了选项、等回复时先显示省略号
  @State sending: boolean = false;
  // 在卡片上点了防社死，先把内容收起来
  @State panicked: boolean = false;

  private onBubbleChanged(): void {
    this.sending = false;
  }

  // 应用恢复运行时，卡片重新显示完整内容
  private onAliveChanged(): void {
    if (this.petAlive === '1') {
      this.panicked = false;
    }
  }

  private currentMode(): string {
    if (this.localMode === 'paper' || this.localMode === 'chibi') {
      return this.localMode;
    }
    return this.widgetMode;
  }

  private penguinImage(): Resource {
    const key = this.penguinKey;
    if (key === 'happy') {
      return $r('app.media.penguin_happy');
    }
    if (key === 'like') {
      return $r('app.media.penguin_like');
    }
    if (key === 'cute') {
      return $r('app.media.penguin_cute');
    }
    if (key === 'shout') {
      return $r('app.media.penguin_shout');
    }
    if (key === 'sad') {
      return $r('app.media.penguin_sad');
    }
    return $r('app.media.penguin_cold');
  }

  private running(): boolean {
    return this.petAlive === '1' && !this.panicked;
  }

  // 小人模式用企鹅图，漫画模式用表情图
  private portrait(): Resource {
    if (this.currentMode() === 'chibi') {
      return this.penguinImage();
    }
    return emotionImage(this.petExpr);
  }

  // 三个选项每次都从 c1/c2/c3 重新拼，卡片跟着最新一组走
  private choiceList(): string[] {
    const out: string[] = [];
    if (this.choice1.length > 0) {
      out.push(this.choice1);
    }
    if (this.choice2.length > 0) {
      out.push(this.choice2);
    }
    if (this.choice3.length > 0) {
      out.push(this.choice3);
    }
    return out;
  }

  private bubbleText(): string {
    if (this.sending) {
      return '……';
    }
    return this.savedBubble;
  }

  @Builder
  choiceItem(label: string) {
    Text(label)
      .fontSize(8)
      .fontColor('#FFFFFF')
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .width('100%')
      .padding({ left: 5, right: 5, top: 3, bottom: 3 })
      .onClick(() => {
        // 直接在卡片里发出去，不打开应用
        this.sending = true;
        postCardAction(this, {
          action: 'message',
          params: {
            'pet_input': label,
            'pet_mode': this.currentMode()
          }
        });
      })
  }

  // 小人图不能和漫画图一样把高度占满整张卡：高度一占满，宽度怎么调都会被高度卡住，
  // 看起来就像「改了没反应」。这里给小人单独一套宽高和位移。
  private portraitWidth(): string {
    return this.currentMode() === 'chibi' ? '40%' : '60%';
  }

  private portraitHeight(): string {
    return this.currentMode() === 'chibi' ? '82%' : '100%';
  }

  private portraitX(): number {
    return this.currentMode() === 'chibi' ? -6 : 26;
  }

  private portraitY(): number {
    return this.currentMode() === 'chibi' ? 8 : 14;
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      if (this.running()) {
        // 大图放右边：小人模式换企鹅图，尺寸比漫画小一号
        Image(this.portrait())
          .width(this.portraitWidth())
          .height(this.portraitHeight())
          .objectFit(ImageFit.Contain)
          .translate({ x: this.portraitX(), y: this.portraitY() })

        Column() {
          // 顶部：名字 + 当前模式 + 切换按钮；右上角是这一话的标题
          Row() {
            Text(this.petName)
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(C_INK)
            Text(this.currentMode() === 'chibi' ? '小人' : '漫画')
              .fontSize(7)
              .fontColor('#FFFFFF')
              .backgroundColor(C_PINK)
              .borderRadius(3)
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .margin({ left: 5 })
            Text(this.currentMode() === 'chibi' ? '漫画' : '小人')
              .fontSize(8)
              .fontColor(C_INK)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: C_INK })
              .borderRadius(4)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .margin({ left: 4 })
              .onClick(() => {
                const next = this.currentMode() === 'chibi' ? 'paper' : 'chibi';
                this.localMode = next;
                // 顺手告诉卡片侧记住选择，失败也不影响这次切换
                postCardAction(this, {
                  action: 'message',
                  params: {
                    'pet_mode': next
                  }
                });
              })
            Blank()
            // 右上角：开屏那张标题图，点一下立刻收起卡片内容
            Image($r('app.media.title_mygo'))
              .width(38)
              .height(18)
              .objectFit(ImageFit.Contain)
              .margin({ left: 6 })
              .onClick(() => {
                this.panicked = true;
                this.sending = false;
                postCardAction(this, {
                  action: 'message',
                  params: {
                    'pet_panic': '1'
                  }
                });
              })
          }
          .width('100%')

          // 左侧：选项按钮 + 对话泡
          Row() {
            Column() {
              // 三个选项共用一个半透明黑底，压在卡片上偏灰
              if (this.choiceList().length > 0) {
                Column() {
                  ForEach(this.choiceList(), (label: string) => {
                    this.choiceItem(label)
                  }, (label: string, index: number) => index.toString() + '_' + label)
                }
                .width('100%')
                .padding(4)
                .backgroundColor('#991A161C')
                .border({ width: 1, color: '#40FFFFFF' })
                .borderRadius(7)
                .margin({ bottom: 4 })
              }
              Text(this.bubbleText())
                .fontSize(10)
                .fontColor('#FFFFFF')
                .lineHeight(15)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
                .padding(7)
                .backgroundColor('#E61A161C')
                .border({ width: 1.5, color: '#CCFFFFFF' })
                .borderRadius(8)
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.End)
            .alignItems(HorizontalAlign.Start)

            Blank()
              .width('40%')
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(VerticalAlign.Bottom)
          .margin({ top: 6, bottom: 2 })
        }
        .width('100%')
        .height('100%')
        .padding({ left: 11, right: 11, top: 10, bottom: 2 })
      } else {
        // 应用没在运行：卡片上只放开屏那张图，文字、按钮、其他图一律不画
        Column() {
          Image($r('app.media.title_mygo'))
            .width('86%')
            .objectFit(ImageFit.Contain)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C_PAPER)
    .border({ width: 2, color: C_INK })
    .borderRadius(18)
    .clip(true)
    .onClick(() => {
      postCardAction(this, {
        action: 'router',
        abilityName: 'EntryAbility'
      });
    })
  }
}
