# 漫画桌宠 · Manga Desk Pet

一页会说话的漫画。**漫画桌宠**是一款用 ArkTS 和 ArkUI 开发的 HarmonyOS 陪伴应用。你可以在漫画分镜里和「阿绫」聊天，把她切换成桌面小人或书签，也可以把 Q 版卡片添加到鸿蒙系统桌面。

## 主要功能

| 功能 | 体验 |
| --- | --- |
| 漫画对话 | 点自己的分镜输入文字，阿绫的回复会逐字出现在气泡里。旁白和内心独白随互动变化。 |
| 三种应用内形态 | 在菜单里切换「漫画」「小人」「书签」。小人带有呼吸和浮动动画，书签从画面侧边露出角色侧脸。 |
| 本地与 AI 对话 | 默认使用内置台词库，打开即可聊。也可以配置兼容 OpenAI Chat Completions 接口的模型服务。 |
| 对话与记忆 | 在设备本地保存对话、记忆和设置。在「记忆」面板查看记录，也可以清空对话与记忆。 |
| 日常提醒 | 应用内支持喝水、吃饭、久坐、晚间关怀和睡觉提醒，设有安静时段，并会降低被忽略的提醒频率。 |
| Q 版桌面卡片 | 将 2×4 卡片添加到系统桌面，查看角色台词和时段提醒，点卡片返回应用。 |

## 快速开始

需要支持 **HarmonyOS 6.1.0（API 23）** 的 DevEco Studio 和 HarmonyOS SDK。工程的目标版本和兼容版本均配置为 API 23，已提交版本的设备类型为手机。 [HarmonyOS 6.1.0 版本说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/overview-610/)

```bash
git clone https://github.com/LuoxiayingWanqiu/manga-desk-pet-harmony.git
cd manga-desk-pet-harmony
```

1. 在 DevEco Studio 中打开工程根目录，等待 Hvigor 完成同步。
2. 选择兼容的手机模拟器或连接支持 API 23 的 HarmonyOS 真机。使用真机时，在 **Project Structure → Signing Configs** 中配置调试签名。 [DevEco Studio 自动签名文档](https://developer.huawei.com/consumer/cn/doc/doccenter-deveco-studio/ide-signing-auto)
3. 选择 `entry` 模块，点击 **Run** 安装并启动应用。
4. 在漫画页点自己的分镜开始聊天。想添加卡片时，打开 **菜单 → 桌面宠物 / Q版卡片 → 添加到桌面**，按系统提示确认。

## 配置 AI 对话

在应用里打开「设置」，选择服务商预设或手动填写 **Base URL、模型名称和 API Key**，保存后发送一条消息。内置预设包括 DeepSeek、通义千问、Kimi、智谱 GLM、OpenRouter 和 Ollama。

- **本地台词模式**。将 API Key 留空，应用直接从内置台词库生成回复。
- **模型服务模式**。填写 API Key 后，应用会将其作为 Bearer 凭据发送到所选服务，并提交本轮消息、近期对话和部分记忆摘要。设置保存在设备本地。
- **自定义地址**。可以填写服务商的 API 基础地址，应用会拼接 `/chat/completions`。也可以填写完整的 Chat Completions 地址。如果 Ollama 跑在电脑上，手机端填写手机能访问的电脑地址。

## 工程结构

```text
.
├── AppScope/                       # 应用级配置、名称和图标
├── build-profile.json5             # 产品、SDK 和签名配置
├── hvigor/                         # Hvigor 构建配置
└── entry/src/main/
    ├── ets/
    │   ├── pages/                  # 主页面与交互流程
    │   ├── components/             # 漫画分镜、小人、书签和设置面板
    │   ├── model/                  # 数据模型、默认配置与服务商预设
    │   ├── service/                # AI 请求、本地存储、提醒与卡片同步
    │   ├── entryformability/       # 桌面卡片扩展入口
    │   └── widget/pages/           # Q 版桌面卡片界面
    ├── resources/base/             # 立绘、卡片素材和页面配置
    └── module.json5                # 模块、设备类型、权限和扩展声明
```

想换角色立绘，可以在 `entry/src/main/resources/base/media/` 替换 `bust.png`（漫画半身）、`body.png`（小人全身）和 `head.png`（书签侧脸），保留文件名后重新构建。

## 开发中的悬浮窗

由于鸿蒙系统问题，目前还无法做出如同PC端一样形式的悬浮窗
