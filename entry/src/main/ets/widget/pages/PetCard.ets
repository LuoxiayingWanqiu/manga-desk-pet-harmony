let storage = new LocalStorage();

const C_INK: string = '#1A161C';
const C_GRAY: string = '#928A9C';
const C_PINK: string = '#D61E7A';
const C_PAPER: string = '#FCF9FB';
const C_SKY: string = '#FCEBF3';

@Entry(storage)
@Component
struct PetCard {
  @LocalStorageProp('name') petName: string = '高松灯';
  @LocalStorageProp('count') petCount: string = '第一次见面';
  @LocalStorageProp('bubble') savedBubble: string = '点我，跟你说说话。';
  @State reminder: string = '';
  @State hasReminder: boolean = false;

  private bubbleText(): string {
    if (this.reminder.length > 0) {
      return this.reminder;
    }
    return this.savedBubble;
  }

  private updateReminder(value: number): void {
    const date = new Date(value * 1000);
    const minutes = date.getHours() * 60 + date.getMinutes();
    let text = '';
    if (minutes >= 11 * 60 + 30 && minutes < 11 * 60 + 41) {
      text = '到饭点了。先吃饭，别拖。';
    } else if (minutes >= 17 * 60 + 30 && minutes < 17 * 60 + 41) {
      text = '该吃饭了。凉的也行，别不吃。';
    } else if (minutes >= 10 * 60 && minutes < 10 * 60 + 11) {
      text = '我倒了杯水，你也来一口？';
    } else if (minutes >= 14 * 60 && minutes < 14 * 60 + 11) {
      text = '喝口水。顺便把肩膀放下来。';
    } else if (minutes >= 16 * 60 + 30 && minutes < 16 * 60 + 41) {
      text = '杯子空了吧，去接一杯。';
    } else if (minutes >= 22 * 60 && minutes < 22 * 60 + 11) {
      text = '今天辛苦了。要说说吗？';
    } else if (minutes >= 23 * 60 + 10 && minutes < 23 * 60 + 21) {
      text = '很晚了。今天到这儿吧。';
    }
    this.reminder = text;
    this.hasReminder = text.length > 0;
  }

  build() {
    Stack() {
      Image($r('app.media.widget_bg'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      Row() {
        Column() {
          Row() {
            Text(this.petName)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(C_INK)
            Text('Q版')
              .fontSize(7)
              .fontColor('#FFFFFF')
              .backgroundColor(C_PINK)
              .borderRadius(3)
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .margin({ left: 4 })
          }
          .width('100%')

          Blank()

          Column() {
            if (this.hasReminder) {
              Text('提醒')
                .fontSize(7)
                .fontColor('#FFFFFF')
                .backgroundColor(C_INK)
                .borderRadius(3)
                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                .margin({ bottom: 4 })
            }
            Text(this.bubbleText())
              .fontSize(11)
              .fontColor(C_INK)
              .lineHeight(16)
              .maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(8)
          .backgroundColor('#FFFFFF')
          .border({ width: 2, color: C_INK })
          .borderRadius(12)
          .margin({ top: 7 })

          Blank()

          Row() {
            Text(this.petCount)
              .fontSize(8)
              .fontColor(C_GRAY)
              .layoutWeight(1)
            TextClock()
              .format('HH:mm')
              .fontSize(8)
              .fontColor(C_GRAY)
              .onDateChange((value: number) => {
                this.updateReminder(value);
              })
          }
          .width('100%')
        }
        .width('58%')
        .height('100%')
        .padding({ left: 10, right: 4, top: 9, bottom: 8 })
        .alignItems(HorizontalAlign.Start)

        Stack({ alignContent: Alignment.Bottom }) {
          Row() {
          }
          .width('64%')
          .aspectRatio(1)
          .backgroundColor('#FBE3EE')
          .borderRadius(999)
          .align(Alignment.Center)
          .margin({ bottom: 8 })

          Row() {
          }
          .width('66%')
          .height(5)
          .backgroundColor('#E8E0EA')
          .borderRadius(3)
          .align(Alignment.Bottom)
          .margin({ bottom: 12 })

          Image($r('app.media.body'))
            .height('94%')
            .objectFit(ImageFit.Contain)
            .align(Alignment.Bottom)
            .margin({ bottom: 4 })
        }
        .width('42%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C_SKY)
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
