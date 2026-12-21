<div align="center">
<img src="assets/picture/yachiyo_circle_icon.png" width="256" />

# Project Yachiyo
_✨ For the pancake. ✨_

[English README](README.en.md) · [MIT License](LICENSE)

</div>

## 简介

**Project Yachiyo** 是一个旨在构建「生命运行时」的项目。  
它的最终目标在于创建一个「数字生命」；当然，无论她是八千代还是其他的任何一个角色。

你可能会「ん?」，不过这并不奇怪。  
项目开发的原因，是因为我们认为仅靠 LLM 的方案不太能实现这个目标 —— 它可能并不是我们的最终答案。不过，我仍然坚信我们能够无限接近这个目标。

也因此，项目使用了一些**特别的设计**来向这个目标探索：  
例如提供状态；或者通过一些手段以触发主动消息，等等。其中有一些也可能是过往的经典设计？  
不过现在，其他未说明的大多数设想**还需要落地和验证**；由于一些个人经验的不足，这个过程可能有点缓慢。

> 非常欢迎探讨或者聊天！  
> 请跳转到 [#交流](#交流) 一节来与我联系 :>

当前，第一个版本仍处于预览期，主要面向开发人员和感兴趣的同学。它并不完美，并且可能无法区别于其他类似项目或 chatbot；但是第一步仍然是很重要的。

我们的项目仍在活跃开发中。请注意，第一个版本实际上并不完善。

## ✨ 快速开始

如你所见，第一个版本实在是太过简单。相应的，这些步骤**也许**也非常简单。（笑）

> [!IMPORTANT]  
> 在开始之前，我们得先知道这些风险：（免责声明）  
> - 本地优先。我们没做任何的认证与防护。因此，请将其部署在你的受信任的机器上。将其暴露于不受信任的局域网同样也是**不太推荐的**。也不太推荐将其**直接暴露于公网**。
> - 实验性的协议：我们的 JSON 协议还在探索中，因此**不太推荐**你来通过编写或者 vibe 一个客户端。~~大量 token 持有者可以忽略这句话。~~

粗略划分的话，Project Yachiyo 包含两大部分。其一，服务端；其二，外部接入的客户端。

### 服务端
1. 下载 **Releases** 里的 server 程序。  
对于未提供相应平台的（真的会有吗），可以尝试本地编译看看。你也可以直接使用 `task server:build` 来完成这一步，构建的输出在 `/build` 里。
2. 使用你的配置，编辑相应的 `config.example.yaml`，并将其**重命名**为 `config.yaml`。
3. ✨ 尝试使用。

### 客户端

当前维护的客户端包含 Flutter 客户端 `Pancake!`、QQ 官方机器人客户端 `yachiyo-qq` 与 Cordis 工具客户端 `yachiyo-cordis`。

#### 对于 Flutter 客户端（推荐）：

Flutter 客户端 `Pancake!` 被设计为跨平台应用，所以这也是使用 Flutter 的原因。  
**注意**！对于除了 `Android` 和 `Windows` 的其他 Flutter 支持平台，都缺少一些必要的测试与实机验证。  
也因此，在 `Linux` 之类的平台使用 `Pancake!` 可能会有些意想不到的问题。

`Pancake!` 允许您更改连接地址，监控 Runtime 的 State 属性，以及与 Runtime 进行交流。

当前阶段，`Pancake!` 使用基于 Websocket 的 JSON 协议进行双端通信。  
我们计划未来会使用 gRPC 之类的技术。

1. 在 Releases 里下载对应版本的 `Pancake!` 应用。  
对于未被提供的平台，你可以尝试着为你的平台自行编译。  
你也可以通过运行 `task pancake [-- BUILD_TARGET]` 来完成这一步。
    - `task pancake` 与 `task pancake:release` 默认编译 Windows 版本。  
    当然你也可以指定特定平台，比如对于 Android 可以用 `task pancake -- apk`，对于 Windows 则用 `task pancake -- windows`。
    - `[BUILD_TARGET]` 可以是 `aar`, `apk`, `web` 或其他 Flutter 支持平台的任何一种。运行 `flutter build` 来查阅其他支持的平台（这当然是对的，因为 task 任务肯定会使用 Flutter 的相关命令）。
2. 运行它。
3. 记得在应用内配置服务端地址。

#### 对于 QQ 客户端：

该模块 `yachiyo-client/qq/` 由 Antigravity（Gemini 4 Neon）独立编写完成。

QQ 客户端 [`yachiyo-client/qq`](yachiyo-client/qq/README.md) 是一个独立的 Go 客户端，用于通过 **QQ 官方机器人 API v2** 将 QQ 群聊与私聊接入 `yachiyo-gateway`（`wsjson`），内置终端扫码绑定流程，支持本地 SQLite 缓存与多个 QQ 相关工具。

1. 在 Releases 里下载对应平台（Linux / Windows）的 `yachiyo-qq` 压缩包；  
也可以在项目根目录运行 `task qq:build` 编译（产物位于 `build/qq/`），或直接运行 `task qq` 一键构建并启动。
2. 复制 `config.example.yaml` 为 `config.yaml`（首次启动若不存在也会自动生成），按需调整 `yachiyo.gateway_url`（默认 `ws://127.0.0.1:16899/ws/`）。
3. 运行 `./yachiyo-qq -config config.yaml`；若未配置 `app_id` / `app_secret`，程序会自动在终端拉起手机 QQ 扫码绑定并回写保存。

详细配置项、协议映射与工具列表请参阅 [QQ 客户端 README](yachiyo-client/qq/README.md)。

#### 对于 Cordis 客户端：

该模块 `yachiyo-client/cordis/` 由 OpenAI Codex（GPT-6.3 Astra）独立编写完成。

Cordis 客户端 [`yachiyo-client/cordis`](yachiyo-client/cordis/README.md) 是一个独立的 TypeScript 客户端，通过 `yachiyo-gateway`（`wsjson`）将 Cordis 插件注册为 Yachiyo 可以调用的工具。内置默认开启的 DeepSeek 插件提供搜索网页、阅读网页正文的能力。

1. 安装 **Node.js 24 或以上版本**，在 Releases 里下载跨平台的 `yachiyo-cordis` 压缩包，解压后进入目录运行 `npm ci`。
   也可以在项目根目录运行 `task cordis:build` 构建（产物位于 `build/cordis/`），或直接运行 `task cordis` 一键构建并启动。
2. 在解压或构建目录运行 `npm start`。首次启动会自动生成 `cordis.yml` 和客户端 UUID，默认连接 `ws://localhost:16899/ws/`。
3. 在 `cordis.yml` 中按需调整 `gateway`，并在 `deepseek` 插件的 `config.apiKey` 中填入 DeepSeek API Key。留空时不会注册联网工具，也可以设置 `disabled: true` 禁用插件。

详细配置与插件编写示例请参阅 [Cordis 客户端 README](yachiyo-client/cordis/README.md)。

### 关于提示词的撰写

开源的 Prompt 是初版的简化版。  
由于这些那些的原因及顾虑，初版 Prompt 现在暂时是 private 的。  

如果你愿意，你当然可以撰写一份属于你自己的 system prompt。

但无论如何，一个可用的 prompt 需要含有以下的部分：

#### 1. 限制模型的输出

啃一下代码可能会有用。（我没说谁来啃.jpg）  
下面是模型输出必须遵循的 JSON 格式的**示意**，可以直接喂进去。

```json
{
  "thoughts": string,
  "change": {
    "affect_press": [
      {
        "emotion": string,
        "intensity": {"level": string, "value": double}
      },
      ...
    ],
    "concerns": {
      "add": [],
      "update": [],
      "delete": []
    }
  }
}
```

> [!IMPORTANT]  
> 关于上述 JSON 输出的字段，均有**一定的限制**，你可以在我们给出的 [示例 Prompt](/assets/prompt/system.md) 中查看。

#### 2. 角色的设置。

请你自助。

## 文档

文档被存储在 `yachiyo-docs` 目录下。

可以访问一个简单的开发文档的站点 [Project Yachiyo Docs](https://yachiyo.zako.ink)。

## 交流

如果你对这个项目感兴趣，非常欢迎共同讨论！( •̀ ω •́ )✧  
你可以通过邮件 `me[at]zako.ink` 来联系我。

另外，如果你是一个使用者，你也可以加入我们的群组来交流讨论，无论是吹水还是你自己的想法：
- Telegram 群组：[@project_yachiyo](https://t.me/project_yachiyo)
- QQ 群组：[1126376305](https://qm.qq.com/q/u7w1xQ3a2k)

## 协议
Project Yachiyo 以 [MIT License](LICENSE) 的形式开源。

## 致谢

- **月见八千代** - 从 *[超かぐや姫！(Cosmic Princess Kaguya!)](https://www.cho-kaguyahime.com/)* 中姗姗走来的角色，是开发 Project Yachiyo 的楔子。
    - 默认的 system prompt 改编于其背景故事及其人格。
    - 默认的头像与项目图标，是在 ChatGPT 的协助下完成的 —— 基于角色原本的设计，并借鉴了 Grok Bot 的艺术风格。

    **我由衷感谢 *超かぐや姫！* 的创作者们，创作了一个激发该项目开发的角色。太伟大了。**
- **松饼图标** - 图标 [`pancake_icon.png`](/assets/picture/pancake.png) 取自以 MIT License 方式开源的 [Microsoft Fluent UI Emoji](https://github.com/microsoft/fluentui-emoji)。
