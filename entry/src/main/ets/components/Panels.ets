import {
  PET_GRAY,
  PET_INK,
  PET_INK_SOFT,
  PET_PAPER,
  PET_PENGUIN_PERSONA,
  PET_PERSONA,
  PET_PROVIDERS,
  PET_PINK_DEEP,
  PET_SURFACE,
  PetConfig,
  PetMessage,
  ProviderPreset
} from '../model/PetModels';
import { STORY_STAGES } from '../service/Story';
import { PERSONA_SLOTS } from '../service/PetStore';
import { emotionImage } from '../service/Emotions';

function clockText(ts: number): string {
  const date = new Date(ts);
  const hour = date.getHours();
  const minute = date.getMinutes();
  return (hour < 10 ? '0' : '') + hour.toString() + ':' + (minute < 10 ? '0' : '') + minute.toString();
}

@Component
struct SettingField {
  @Prop label: string;
  @Prop fieldValue: string;
  @Prop placeholder: string;
  @Prop isSecret: boolean;
  onValue: (value: string) => void = () => {
  };

  build() {
    Column({ space: 4 }) {
      Text(this.label)
        .fontSize(9)
        .fontColor(PET_GRAY)
      TextInput({ text: this.fieldValue, placeholder: this.placeholder })
        .width('100%')
        .height(38)
        .fontSize(12)
        .fontColor(PET_INK)
        .placeholderColor('#B9AFBE')
        .backgroundColor('#FFFFFF')
        .border({ width: 1.4, color: PET_INK })
        .borderRadius(9)
        .padding({ left: 10, right: 10 })
        .type(this.isSecret ? InputType.Password : InputType.Normal)
        .onChange((value: string) => {
          this.onValue(value);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
export struct SettingsPanel {
  @Prop initial: PetConfig;
  onSave: (cfg: PetConfig) => void = () => {
  };
  onClose: () => void = () => {
  };
  @State nameUser: string = '';
  @State nameChar: string = '';
  @State provider: string = '';
  @State baseUrl: string = '';
  @State model: string = '';
  @State apiKey: string = '';
  @State tempText: string = '';
  @State activePreset: string = '';

  aboutToAppear(): void {
    this.nameUser = this.initial.nameUser;
    this.nameChar = this.initial.nameChar;
    this.provider = this.initial.provider;
    this.baseUrl = this.initial.baseUrl;
    this.model = this.initial.model;
    this.apiKey = this.initial.apiKey;
    this.tempText = this.initial.temperature.toString();
    this.activePreset = this.initial.provider;
  }

  private chooseProvider(preset: ProviderPreset): void {
    this.provider = preset.key;
    this.baseUrl = preset.baseUrl;
    this.model = preset.model;
    this.activePreset = preset.key;
  }

  private submit(): void {
    const trimmedUser = this.nameUser.trim();
    const trimmedChar = this.nameChar.trim();
    const parsedTemp = parseFloat(this.tempText);
    const temperature = Number.isFinite(parsedTemp) && parsedTemp > 0 ? parsedTemp : 0.85;
    const cfg: PetConfig = {
      provider: this.provider,
      baseUrl: this.baseUrl.trim(),
      model: this.model.trim(),
      apiKey: this.apiKey.trim(),
      temperature: temperature,
      maxTokens: this.initial.maxTokens,
      persona: this.initial.persona,
      nameUser: trimmedUser.length > 0 ? trimmedUser.substring(0, 8) : '你',
      nameChar: trimmedChar.length > 0 ? trimmedChar.substring(0, 8) : '她',
      panicOn: this.initial.panicOn
    };
    this.onSave(cfg);
  }

  build() {
    Column() {
      Row() {
        Text('设置')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Blank()
        Text('×')
          .fontSize(22)
          .fontColor(PET_INK_SOFT)
          .padding({ left: 10, right: 4, top: 0, bottom: 4 })
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .padding({ bottom: 8 })

      Scroll() {
        Column({ space: 10 }) {
          Text('服务商')
            .fontSize(9)
            .fontColor(PET_GRAY)
            .width('100%')
            .textAlign(TextAlign.Start)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(PET_PROVIDERS, (preset: ProviderPreset) => {
              Text(preset.label)
                .fontSize(10)
                .fontColor(this.activePreset === preset.key ? '#FFFFFF' : PET_INK)
                .backgroundColor(this.activePreset === preset.key ? PET_PINK_DEEP : '#F2EAF3')
                .borderRadius(10)
                .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                .margin({ right: 6, bottom: 6 })
                .onClick(() => {
                  this.chooseProvider(preset);
                })
            }, (preset: ProviderPreset): string => preset.key)
          }
          .width('100%')

          SettingField({
            label: '你的名字',
            fieldValue: this.nameUser,
            placeholder: '你',
            isSecret: false,
            onValue: (value: string) => {
              this.nameUser = value;
            }
          })
          SettingField({
            label: '她的名字',
            fieldValue: this.nameChar,
            placeholder: '高松灯',
            isSecret: false,
            onValue: (value: string) => {
              this.nameChar = value;
            }
          })
          SettingField({
            label: '接口地址',
            fieldValue: this.baseUrl,
            placeholder: 'https://api.deepseek.com/v1',
            isSecret: false,
            onValue: (value: string) => {
              this.baseUrl = value;
            }
          })
          SettingField({
            label: '模型',
            fieldValue: this.model,
            placeholder: 'deepseek-chat',
            isSecret: false,
            onValue: (value: string) => {
              this.model = value;
            }
          })
          SettingField({
            label: 'API Key',
            fieldValue: this.apiKey,
            placeholder: 'sk-...',
            isSecret: false,
            onValue: (value: string) => {
              this.apiKey = value;
            }
          })
          SettingField({
            label: '温度（0.1 - 1.5）',
            fieldValue: this.tempText,
            placeholder: '0.85',
            isSecret: false,
            onValue: (value: string) => {
              this.tempText = value;
            }
          })

          Row() {
            Text('清空 Key')
              .fontSize(10)
              .fontColor(PET_PINK_DEEP)
              .padding({ top: 2, bottom: 2 })
              .onClick(() => {
                this.apiKey = '';
              })
            Blank()
            Text('保存时为空即删除')
              .fontSize(9)
              .fontColor(PET_GRAY)
          }
          .width('100%')

          Text('Key 保存在应用私有文件 api_key.txt，发消息时才读取，不会上传；留空保存会删除。')
            .fontSize(9)
            .fontColor(PET_GRAY)
            .lineHeight(14)
            .width('100%')
            .margin({ top: 2, bottom: 4 })
        }
        .width('100%')
        .padding({ right: 2 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      Row({ space: 10 }) {
        Button('取消')
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor(PET_INK)
          .backgroundColor('#F2EAF3')
          .borderRadius(12)
          .onClick(() => {
            this.onClose();
          })
        Button('保存')
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor('#FFFFFF')
          .backgroundColor(PET_PINK_DEEP)
          .borderRadius(12)
          .onClick(() => {
            this.submit();
          })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('92%')
    .height('84%')
    .padding(16)
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(20)
    .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 10 })
    .onClick(() => {
    })
  }
}

@Component
export struct MemoryPanel {
  @Prop messages: PetMessage[];
  @Prop charName: string;
  onClose: () => void = () => {
  };
  onClear: () => void = () => {
  };

  build() {
    Column() {
      Row() {
        Text('过往经历')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Text('共 ' + this.messages.length.toString() + ' 条对话')
          .fontSize(10)
          .fontColor(PET_GRAY)
          .margin({ left: 8 })
        Blank()
        Text('×')
          .fontSize(22)
          .fontColor(PET_INK_SOFT)
          .padding({ left: 10, right: 4, top: 0, bottom: 4 })
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .padding({ bottom: 10 })

      if (this.messages.length === 0) {
        Column() {
          Text('（还没有对话记录。）')
            .fontSize(12)
            .fontColor(PET_INK_SOFT)
          Text('跟她说句话，就会出现在这里。')
            .fontSize(10)
            .fontColor(PET_GRAY)
            .margin({ top: 6 })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.messages.slice().reverse(), (item: PetMessage, index: number) => {
              Column() {
                Row() {
                  Text(item.role === 'user' ? '你' : this.charName)
                    .fontSize(9)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(item.role === 'user' ? PET_PINK_DEEP : PET_INK)
                  Blank()
                  Text(clockText(item.ts))
                    .fontSize(8)
                    .fontColor(PET_GRAY)
                }
                .width('100%')

                Text(item.text)
                  .fontSize(12)
                  .fontColor(PET_INK)
                  .lineHeight(18)
                  .width('100%')
                  .margin({ top: 4 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding(9)
              .backgroundColor(item.role === 'user' ? '#FFF5FA' : '#FFFFFF')
              .border({ width: 1.2, color: '#E6DEE8' })
              .borderRadius(10)
            }, (item: PetMessage, index: number): string => item.ts.toString() + '_' + index.toString())
          }
          .width('100%')
          .padding({ right: 2 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }

      Row({ space: 10 }) {
        Button('清空')
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor(PET_PINK_DEEP)
          .backgroundColor('#F9EAF1')
          .borderRadius(12)
          .onClick(() => {
            this.onClear();
          })
        Button('关闭')
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor(PET_INK)
          .backgroundColor('#F2EAF3')
          .borderRadius(12)
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('92%')
    .height('70%')
    .padding(16)
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(20)
    .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 10 })
    .onClick(() => {
    })
  }
}

@Component
export struct MenuPanel {
  @Prop mode: string;
  onClose: () => void = () => {
  };
  onSpeak: () => void = () => {
  };
  onMode: (mode: string) => void = () => {
  };
  onSettings: () => void = () => {
  };
  onMemory: () => void = () => {
  };
  onStory: () => void = () => {
  };
  onPersona: () => void = () => {
  };
  onDesktop: () => void = () => {
  };
  onClear: () => void = () => {
  };
  // 防社死开关状态与切换回调
  @Prop panicOn: boolean = false;
  onPanicToggle: (on: boolean) => void = () => {
  };

  build() {
    Column() {
      Row() {
        Text('菜单')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Blank()
        Text('×')
          .fontSize(22)
          .fontColor(PET_INK_SOFT)
          .padding({ left: 10, right: 4, top: 0, bottom: 4 })
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .padding({ bottom: 10 })

      Row({ space: 8 }) {
        Text('漫画')
          .fontSize(11)
          .fontColor(this.mode === 'paper' ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.mode === 'paper' ? PET_INK : '#F2EAF3')
          .borderRadius(12)
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .onClick(() => {
            this.onMode('paper');
          })
        Text('小人')
          .fontSize(11)
          .fontColor(this.mode === 'chibi' ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.mode === 'chibi' ? PET_INK : '#F2EAF3')
          .borderRadius(12)
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .onClick(() => {
            this.onMode('chibi');
          })
        Text('书签')
          .fontSize(11)
          .fontColor(this.mode === 'bookmark' ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.mode === 'bookmark' ? PET_INK : '#F2EAF3')
          .borderRadius(12)
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .onClick(() => {
            this.onMode('bookmark');
          })
        Text('我的')
          .fontSize(11)
          .fontColor(this.mode === 'me' ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.mode === 'me' ? PET_INK : '#F2EAF3')
          .borderRadius(12)
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .onClick(() => {
            this.onMode('me');
          })
      }
      .width('100%')
      .padding({ bottom: 10 })

      Row() {
        Column({ space: 2 }) {
          Text('说话')
            .fontSize(13)
            .fontColor(PET_INK)
          Text('回到漫画页，点你的格子')
            .fontSize(9)
            .fontColor(PET_GRAY)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .onClick(() => {
          this.onSpeak();
        })
        Text('›')
          .fontSize(18)
          .fontColor(PET_GRAY)
      }
      .width('100%')
      .padding({ top: 8, bottom: 8 })

      Divider().color('#E6DEE8')

      Row() {
        Column({ space: 2 }) {
          Text('桌面宠物 / 漫画卡片')
            .fontSize(12)
            .fontColor(PET_INK)
          Text('让她一直留在桌面上，跟着对话走')
            .fontSize(9)
            .fontColor(PET_GRAY)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .padding({ top: 9, bottom: 9 })
        .onClick(() => {
          this.onDesktop();
        })
        Text('›')
          .fontSize(18)
          .fontColor(PET_GRAY)
      }
      .width('100%')

      Divider().color('#E6DEE8')

      Row() {
        Text('过往经历')
          .fontSize(12)
          .fontColor(PET_INK)
          .layoutWeight(1)
          .padding({ top: 11, bottom: 11 })
          .onClick(() => {
            this.onMemory();
          })
        Text('›')
          .fontSize(18)
          .fontColor(PET_GRAY)
      }
      .width('100%')

      Divider().color('#E6DEE8')

      Row() {
        Column({ space: 2 }) {
          Text('剧情')
            .fontSize(12)
            .fontColor(PET_INK)
          Text('看看你们走到哪一段了')
            .fontSize(9)
            .fontColor(PET_GRAY)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .onClick(() => {
          this.onStory();
        })
        Text('›')
          .fontSize(18)
          .fontColor(PET_GRAY)
      }
      .width('100%')
      .padding({ top: 10, bottom: 10 })

      Divider().color('#E6DEE8')

      Row() {
        Column({ space: 2 }) {
          Text('性格')
            .fontSize(12)
            .fontColor(PET_INK)
          Text('存五条性格，漫画和小人各选一条')
            .fontSize(9)
            .fontColor(PET_GRAY)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .onClick(() => {
          this.onPersona();
        })
        Text('›')
          .fontSize(18)
          .fontColor(PET_GRAY)
      }
      .width('100%')
      .padding({ top: 10, bottom: 10 })

      Divider().color('#E6DEE8')

      Row() {
        Text('设置')
          .fontSize(12)
          .fontColor(PET_INK)
          .layoutWeight(1)
          .padding({ top: 11, bottom: 11 })
          .onClick(() => {
            this.onSettings();
          })
        Text('›')
          .fontSize(18)
          .fontColor(PET_GRAY)
      }
      .width('100%')

      Divider().color('#E6DEE8')

      Row() {
        Column({ space: 2 }) {
          Text('防社死')
            .fontSize(12)
            .fontColor(PET_INK)
          Text('打开后，连点页面底部标题两次：马上静音、卡片收起并退出应用')
            .fontSize(9)
            .fontColor(PET_GRAY)
            .maxLines(2)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.panicOn })
          .selectedColor(PET_PINK_DEEP)
          .onChange((on: boolean) => {
            this.onPanicToggle(on);
          })
      }
      .width('100%')
      .padding({ top: 8, bottom: 8 })

      Divider().color('#E6DEE8')

      Text('撕毁对话与过往经历')
        .fontSize(12)
        .fontColor(PET_PINK_DEEP)
        .width('100%')
        .padding({ top: 13, bottom: 13 })
        .onClick(() => {
          this.onClear();
        })
    }
    .width('88%')
    .padding(16)
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(20)
    .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 10 })
    .onClick(() => {
    })
  }
}

@Component
export struct DesktopPanel {
  @Prop charName: string;
  @Prop emotion: string = '冷淡';
  onClose: () => void = () => {
  };
  onAddWidget: () => void = () => {
  };
  onSyncWidget: () => void = () => {
  };

  build() {
    Column() {
      Row() {
        Text('桌面宠物')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Blank()
        Text('×')
          .fontSize(22)
          .fontColor(PET_INK_SOFT)
          .padding({ left: 10, right: 4, top: 0, bottom: 4 })
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')

      Row({ space: 14 }) {
        // 漫画卡片预览：无框大图在右，文字在左下
        Stack({ alignContent: Alignment.BottomEnd }) {
          Image(emotionImage(this.emotion))
            .width('42%')
            .height('88%')
            .objectFit(ImageFit.Contain)
            .translate({ x: 18 })

          Column() {
            Row() {
              Text(this.charName)
                .fontSize(8)
                .fontWeight(FontWeight.Bold)
                .fontColor(PET_INK)
              Blank()
              Row()
                .width('38%')
                .height(5)
                .backgroundColor('#EFE8F0')
                .borderRadius(2)
            }
            .width('100%')

            Row() {
              Column({ space: 4 }) {
                // 选项：一组共用半透明黑底
                Column({ space: 3 }) {
                  Row()
                    .width('100%')
                    .height(4)
                    .backgroundColor('#D9FFFFFF')
                    .borderRadius(1)
                  Row()
                    .width('72%')
                    .height(4)
                    .backgroundColor('#D9FFFFFF')
                    .borderRadius(1)
                }
                .width('100%')
                .padding(4)
                .backgroundColor('#991A161C')
                .borderRadius(5)

                // 对话
                Column({ space: 4 }) {
                  Row()
                    .width('100%')
                    .height(6)
                    .backgroundColor('#E6FFFFFF')
                    .borderRadius(2)
                  Row()
                    .width('84%')
                    .height(6)
                    .backgroundColor('#E6FFFFFF')
                    .borderRadius(2)
                  Row()
                    .width('58%')
                    .height(6)
                    .backgroundColor('#E6FFFFFF')
                    .borderRadius(2)
                }
                .width('100%')
                .padding(5)
                .backgroundColor('#E61A161C')
                .borderRadius(6)
              }
              .layoutWeight(1)
              .justifyContent(FlexAlign.End)
              .alignItems(HorizontalAlign.Start)
              Blank()
                .width('38%')
            }
            .width('100%')
            .layoutWeight(1)
            .alignItems(VerticalAlign.Bottom)
            .margin({ top: 5, bottom: 4 })
          }
          .width('100%')
          .height('100%')
          .padding({ left: 8, right: 8, top: 8, bottom: 4 })
          .alignItems(HorizontalAlign.Start)
        }
        .width(138)
        .height(80)
        .backgroundColor(PET_PAPER)
        .border({ width: 2.5, color: PET_INK })
        .borderRadius(14)
        .clip(true)

        Column({ space: 6 }) {
          Text('漫画桌宠卡片')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(PET_INK)
          Text('把最近一话的她放到系统桌面，台词、表情和话数都跟着对话走。')
            .fontSize(10)
            .fontColor(PET_INK_SOFT)
            .lineHeight(16)
          Text('每次回复后自动同步。')
            .fontSize(10)
            .fontColor(PET_INK_SOFT)
            .lineHeight(16)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 12 })

      Text('说明：鸿蒙手机不允许普通应用把窗口悬浮在其他应用上方；全局悬浮窗只对 PC / 2in1 和系统应用开放。桌面卡片是普通应用能获得的最接近“桌宠常驻”的系统能力。')
        .fontSize(9)
        .fontColor(PET_GRAY)
        .lineHeight(14)
        .width('100%')
        .margin({ top: 12 })

      Blank()

      Row({ space: 10 }) {
        Button('同步台词')
          .layoutWeight(1)
          .height(38)
          .fontSize(12)
          .fontColor(PET_INK)
          .backgroundColor('#F2EAF3')
          .borderRadius(12)
          .onClick(() => {
            this.onSyncWidget();
          })
        Button('添加到桌面')
          .layoutWeight(1.3)
          .height(38)
          .fontSize(12)
          .fontColor('#FFFFFF')
          .backgroundColor(PET_PINK_DEEP)
          .borderRadius(12)
          .onClick(() => {
            this.onAddWidget();
          })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('92%')
    .height('76%')
    .padding(16)
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(20)
    .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 10 })
    .onClick(() => {
    })
  }
}

@Component
export struct PersonaPanel {
  @Prop personas: string[];
  @Prop paperIndex: number;
  @Prop chibiIndex: number;
  onSave: (personas: string[], paper: number, chibi: number) => void = () => {
  };
  onClose: () => void = () => {
  };
  @State slots: string[] = ['', '', '', '', ''];
  @State selected: number = 0;
  @State text: string = '';
  @State paper: number = 0;
  @State chibi: number = 0;

  aboutToAppear(): void {
    for (let i = 0; i < PERSONA_SLOTS; i++) {
      const value = this.personas[i];
      this.slots[i] = typeof value === 'string' ? value : '';
    }
    this.paper = this.paperIndex;
    this.chibi = this.chibiIndex;
    // 默认打开小人正在用的那格，方便直接改
    this.selected = this.chibi;
    this.text = this.slots[this.selected];
  }

  // 切换槽位前先把正在编辑的文字写回去
  private pickSlot(index: number): void {
    this.slots[this.selected] = this.text;
    this.selected = index;
    this.text = this.slots[index];
  }

  private slotBadge(index: number): string {
    const inPaper = this.paper === index;
    const inChibi = this.chibi === index;
    if (inPaper && inChibi) {
      return '漫画+小人';
    }
    if (inPaper) {
      return '漫画';
    }
    if (inChibi) {
      return '小人';
    }
    return '未使用';
  }

  private submit(): void {
    this.slots[this.selected] = this.text;
    const list: string[] = [];
    for (let i = 0; i < PERSONA_SLOTS; i++) {
      list.push(this.slots[i].trim());
    }
    this.onSave(list, this.paper, this.chibi);
  }

  build() {
    Column() {
      Row() {
        Text('性格')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Blank()
        Text('×')
          .fontSize(22)
          .fontColor(PET_INK_SOFT)
          .padding({ left: 10, right: 4, top: 0, bottom: 4 })
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')

      Text('最多存五条性格。漫画和小人可以用不同的性格，对话是连续的。')
        .fontSize(9)
        .fontColor(PET_GRAY)
        .lineHeight(14)
        .width('100%')
        .margin({ top: 6, bottom: 8 })

      Row({ space: 6 }) {
        ForEach(this.slots, (item: string, index: number) => {
          Column({ space: 3 }) {
            Row() {
              Text((index + 1).toString())
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.selected === index ? '#FFFFFF' : PET_INK)
            }
            .justifyContent(FlexAlign.Center)
            .width(46)
            .height(30)
            .backgroundColor(this.selected === index ? PET_PINK_DEEP : '#F2EAF3')
            .borderRadius(9)
            .onClick(() => {
              this.pickSlot(index);
            })
            Text(this.slotBadge(index))
              .fontSize(8)
              .fontColor(this.slotBadge(index) === '未使用' ? PET_GRAY : PET_PINK_DEEP)
          }
        }, (item: string, index: number) => index.toString())
      }
      .width('100%')
      .margin({ bottom: 8 })

      TextArea({ text: this.text, placeholder: '例如：你叫高松灯，说话短，有一点自己的脾气……' })
        .layoutWeight(1)
        .width('100%')
        .fontSize(12)
        .fontColor(PET_INK)
        .placeholderColor('#B9AFBE')
        .backgroundColor('#FFFFFF')
        .border({ width: 1.4, color: PET_INK })
        .borderRadius(10)
        .padding(10)
        .onChange((value: string) => {
          this.text = value;
        })

      Row() {
        Text('恢复默认')
          .fontSize(10)
          .fontColor(PET_GRAY)
          .padding({ top: 8, bottom: 2 })
          .onClick(() => {
            // 第二格是小人的默认凑企鹅，其余格恢复成默认的高松灯
            this.text = this.selected === 1 ? PET_PENGUIN_PERSONA : PET_PERSONA;
          })
        Blank()
        Text(this.text.length.toString() + ' 字')
          .fontSize(9)
          .fontColor(PET_GRAY)
          .padding({ top: 8, bottom: 2 })
      }
      .width('100%')

      Row({ space: 8 }) {
        Text(this.paper === this.selected ? '漫画：这一条' : '用在漫画')
          .layoutWeight(1)
          .height(34)
          .fontSize(11)
          .fontColor(this.paper === this.selected ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.paper === this.selected ? PET_PINK_DEEP : '#F2EAF3')
          .borderRadius(10)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.paper = this.selected;
          })
        Text(this.chibi === this.selected ? '小人：这一条' : '用在小人')
          .layoutWeight(1)
          .height(34)
          .fontSize(11)
          .fontColor(this.chibi === this.selected ? '#FFFFFF' : PET_INK)
          .backgroundColor(this.chibi === this.selected ? PET_PINK_DEEP : '#F2EAF3')
          .borderRadius(10)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.chibi = this.selected;
          })
      }
      .width('100%')
      .margin({ top: 8 })

      Row({ space: 10 }) {
        Button('取消')
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor(PET_INK)
          .backgroundColor('#F2EAF3')
          .borderRadius(12)
          .onClick(() => {
            this.onClose();
          })
        Button('保存')
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor('#FFFFFF')
          .backgroundColor(PET_PINK_DEEP)
          .borderRadius(12)
          .onClick(() => {
            this.submit();
          })
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('92%')
    .height('78%')
    .padding(16)
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(20)
    .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 10 })
    .onClick(() => {
    })
  }
}

@Component
export struct StoryPanel {
  @Prop stage: number;
  onClose: () => void = () => {
  };

  private safeStage(): number {
    if (this.stage < 0) {
      return 0;
    }
    if (this.stage >= STORY_STAGES.length) {
      return STORY_STAGES.length - 1;
    }
    return this.stage;
  }

  private percentText(): string {
    const value = Math.round((this.safeStage() + 1) * 100 / STORY_STAGES.length);
    return value.toString() + '%';
  }

  build() {
    Column() {
      Row() {
        Text('剧情')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(PET_INK)
        Blank()
        Text('×')
          .fontSize(22)
          .fontColor(PET_INK_SOFT)
          .padding({ left: 10, right: 4, top: 0, bottom: 4 })
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .padding({ bottom: 12 })

      Text('地点：' + STORY_STAGES[this.safeStage()].location)
        .fontSize(12)
        .fontColor(PET_INK)
        .width('100%')

      Stack({ alignContent: Alignment.Start }) {
        Row() {
        }
        .width('100%')
        .height(10)
        .backgroundColor('#EFE6F0')
        .borderRadius(5)

        Row() {
        }
        .width(this.percentText())
        .height(10)
        .backgroundColor(PET_PINK_DEEP)
        .borderRadius(5)
      }
      .width('100%')
      .height(10)
      .margin({ top: 10 })

      Text('第 ' + (this.safeStage() + 1).toString() + ' / ' + STORY_STAGES.length.toString() +
        ' 段 · ' + STORY_STAGES[this.safeStage()].title)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(PET_INK)
        .width('100%')
        .margin({ top: 10 })

      if (this.safeStage() + 1 < STORY_STAGES.length) {
        Column({ space: 4 }) {
          Text('下一段：' + STORY_STAGES[this.safeStage() + 1].title)
            .fontSize(11)
            .fontColor(PET_INK_SOFT)
          Text('继续和她说话就会往前推进；聊到「' +
            STORY_STAGES[this.safeStage() + 1].keywords.join('、') + '」会快一些。')
            .fontSize(9)
            .fontColor(PET_GRAY)
            .lineHeight(15)
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .margin({ top: 10 })
      } else {
        Text('已经走到最后一段了。')
          .fontSize(11)
          .fontColor(PET_INK_SOFT)
          .width('100%')
          .margin({ top: 10 })
      }

      Blank()

      Button('知道了')
        .width('100%')
        .height(38)
        .fontSize(13)
        .fontColor('#FFFFFF')
        .backgroundColor(PET_PINK_DEEP)
        .borderRadius(12)
        .margin({ top: 10 })
        .onClick(() => {
          this.onClose();
        })
    }
    .width('88%')
    .height('52%')
    .padding(16)
    .backgroundColor(PET_SURFACE)
    .border({ width: 3, color: PET_INK })
    .borderRadius(20)
    .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 10 })
    .onClick(() => {
    })
  }
}

