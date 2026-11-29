import {
  PET_GRAY,
  PET_INK,
  PET_INK_SOFT,
  PET_PAPER,
  PET_PINK_DEEP,
  PET_SURFACE
} from '../model/PetModels';
import { DotsBackground } from './MangaBackground';

// 「我的」：上面是卡片图，下面是玩家自己的昵称、学校、生日
@Component
export struct MePage {
  @Prop nickname: string;
  @Prop school: string;
  @Prop birthday: string;
  onSave: (nickname: string, school: string, birthday: string) => void = () => {
  };
  onBack: () => void = () => {
  };
  onMenu: () => void = () => {
  };
  // 点底部标题图：防社死退出
  onPanic: () => void = () => {
  };
  @State nameText: string = '';
  @State schoolText: string = '';
  @State birthText: string = '';

  aboutToAppear(): void {
    this.nameText = this.nickname;
    this.schoolText = this.school;
    this.birthText = this.birthday;
  }

  private submit(): void {
    this.onSave(this.nameText.trim(), this.schoolText.trim(), this.birthText.trim());
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      DotsBackground({ showShadow: true })
      Column() {
        Row() {
          Text('我的')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(PET_INK)
          Text('· 个人资料')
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

        Scroll() {
          Column({ space: 12 }) {
            Image($r('app.media.me_card'))
              .width('100%')
              .aspectRatio(1.6)
              .objectFit(ImageFit.Contain)
              .borderRadius(14)

            Column({ space: 10 }) {
              Column({ space: 4 }) {
                Text('昵称')
                  .fontSize(10)
                  .fontColor(PET_GRAY)
                  .width('100%')
                TextInput({ text: this.nameText, placeholder: '还没填写' })
                  .width('100%')
                  .height(36)
                  .fontSize(13)
                  .fontColor(PET_INK)
                  .placeholderColor('#B9AFBE')
                  .backgroundColor('#F7F1F8')
                  .borderRadius(10)
                  .padding({ left: 10, right: 10 })
                  .onChange((value: string) => {
                    this.nameText = value;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Column({ space: 4 }) {
                Text('学校')
                  .fontSize(10)
                  .fontColor(PET_GRAY)
                  .width('100%')
                TextInput({ text: this.schoolText, placeholder: '还没填写' })
                  .width('100%')
                  .height(36)
                  .fontSize(13)
                  .fontColor(PET_INK)
                  .placeholderColor('#B9AFBE')
                  .backgroundColor('#F7F1F8')
                  .borderRadius(10)
                  .padding({ left: 10, right: 10 })
                  .onChange((value: string) => {
                    this.schoolText = value;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Column({ space: 4 }) {
                Text('生日')
                  .fontSize(10)
                  .fontColor(PET_GRAY)
                  .width('100%')
                TextInput({ text: this.birthText, placeholder: '例如 04-19' })
                  .width('100%')
                  .height(36)
                  .fontSize(13)
                  .fontColor(PET_INK)
                  .placeholderColor('#B9AFBE')
                  .backgroundColor('#F7F1F8')
                  .borderRadius(10)
                  .padding({ left: 10, right: 10 })
                  .onChange((value: string) => {
                    this.birthText = value;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Row() {
                Text('资料只存在本地，用来让她记住你。')
                  .fontSize(9)
                  .fontColor(PET_INK_SOFT)
                  .layoutWeight(1)
                Text('保存')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#FFFFFF')
                  .backgroundColor(PET_PINK_DEEP)
                  .borderRadius(12)
                  .padding({ left: 20, right: 20, top: 8, bottom: 8 })
                  .onClick(() => {
                    this.submit();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              .margin({ top: 2 })
            }
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .border({ width: 2, color: PET_INK })
            .borderRadius(16)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: 48 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')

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
