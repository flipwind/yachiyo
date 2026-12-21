<div align="center">
<img src="assets/picture/yachiyo_circle_icon.png" width="256" />

# Project Yachiyo
_✨ For the pancake. ✨_

</div>

## Introduce

Project Yachiyo is a project which **aims to build a life runtime**.  
Its final goal is to create a digital life, whether it's Yachiyo or any other character.

Since we have realized that LLMs alone are not the answer, I still believe that we can get infinitely closer to this goal.

Currently, the first version is **on preview**.  
The branch is still in active development.  
However, the first version will **inevitably be imperfect** and **may not be distinguished from similar products**. But it's important to take the first step.

Notice that the first version is **incomplete**.

## ✨ Quick Start

As you see, the first version is just **too simple**.  
As a result, these steps are also very simple.

> [!IMPORTANT]  
> Before starting, we hope that you have been already aware of **these risks**:  
> - Local first: We **didn't** do any authentication. As the result, please deploy it in trusted machine. Deploy it in open network is **highly not recommended**. Also, **exposed it directly to the LAN or the public network** are also not recommended.
> - Experimental protocol: Since our json protocol is under explore, it's **not suitable** for you to code or vibe a your own client.


Project Yachiyo consists of two parts, the server and the external clients.

### Server

1. Download the server package in **release page**.   
For non-provided platforms, try to compile according to the target platform. You can also just run `task server:build` to complete this step.
2. Edit `config.example.yaml` with your information, and **rename** it to `config.yaml`.
3. Run it.

### Client

The built-in clients include the Flutter client `Pancake!`, the official QQ Bot client `yachiyo-qq`, and the Cordis tool client `yachiyo-cordis`.

#### For flutter client (Recommend):

`Pancake!`, the flutter client, is designed to be a cross-platform application.  
Most flutter-supported platforms, except `Android` and `Windows`, lack necessary tests and verifications, please notice.  
As the result, use `Pancake!` in platforms like `Linux` may have some unexpected problems.

`Pancake!` allows changing the connection address, monitoring runtime state and messaging with the runtime.  

In current period, `Pancake!` uses json over websocket to communicate with the runtime.  
A switch to gRPC is planned in the future.

1. Download the `Pancake!` package on the **release page**.   
For non-provided platforms, try to build it for your target platform. You can also just run `task pancake [-- BUILD_TARGET]` to complete this step.
    - `task pancake` and `task pancake:release` build the Windows application by default.   
    You can also specify a target, such as `task pancake -- apk` for Android or `task pancake -- windows` for Windows.
    - [BUILD_TARGET] can be `aar`, `apk`, `web` or another target supported by Flutter. Run `flutter build` to see the available subcommands.
2. Run it.
3. Enter the server address field to monitor or message with the runtime.

#### For QQ client:

The entire `yachiyo-client/qq/` directory was written by Antigravity (Gemini 4 Neon).

The QQ client [`yachiyo-client/qq`](yachiyo-client/qq/README.en.md) is a standalone Go client that bridges **official QQ Bot API v2** (group and C2C chats) to `yachiyo-gateway` (`wsjson`), featuring an embedded terminal QR bind flow, local SQLite caching, and 7 QQ-specific tools.

1. Download the `yachiyo-qq` archive for your platform (Linux / Windows) from the **release page**;  
or build it from the repository root with `task qq:build` (output in `build/qq/`), or build and run directly with `task qq`.
2. Copy `config.example.yaml` to `config.yaml` (or let the client generate a default one on first launch), and adjust `yachiyo.gateway_url` if needed (default: `ws://127.0.0.1:16899/ws/`).
3. Run `./yachiyo-qq -config config.yaml`. If `app_id` / `app_secret` are empty, the client automatically launches the terminal Mobile QQ QR bind flow and saves the credentials back to `config.yaml`.

For full configuration options, protocol mapping, and exposed tools, see the [QQ Client README](yachiyo-client/qq/README.en.md).

#### For the Cordis client:

The entire `yachiyo-client/cordis/` module was written by OpenAI Codex (GPT-6.3 Astra).

The Cordis client [`yachiyo-client/cordis`](yachiyo-client/cordis/README.en.md) is a standalone TypeScript client that exposes tools from Cordis plugins to Yachiyo through `yachiyo-gateway` (`wsjson`). The built-in DeepSeek plugin is enabled by default and lets Yachiyo search the web and read web pages.

1. Install **Node.js 24 or later**. Download the cross-platform `yachiyo-cordis` archive from **Releases**, extract it, and run `npm ci` in the extracted directory.
   To build from source, run `task cordis:build` from the repository root. The output goes to `build/cordis/`. You can also run `task cordis` to build and start the client in one step.
2. Run `npm start` in the extracted or built directory. On first launch, the client generates `cordis.yml` and a client UUID, then connects to `ws://localhost:16899/ws/` by default.
3. In `cordis.yml`, adjust `gateway` if needed and set `config.apiKey` under `deepseek` to your DeepSeek API key. Leave the key blank to skip registering the web tools, or set `disabled: true` to disable the plugin.

For configuration details and a plugin example, see the [Cordis Client README](yachiyo-client/cordis/README.en.md).

### About Prompt

Prompt for public is **a simplified version** of the origin.  
For some reason, the original prompt is private temporarily.

**Please notice that the builtin prompt is written by Chinese.**

If you hope, you can provide your own system prompt.  

Any way, a **valid** prompt should have the following parts:

#### 1. Constrain the model's output.  
It may helps a lot by reading the code.  
Following is the **must** output json format.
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
> For the JSON output, there are some **restrictions**. For more details, see the [example prompt](/assets/prompt/system.md). :>

#### 2. Character's setup
As you wish.

## Documentation

The documents are stored in `yachiyo-docs`.

A simple development documentation site is available at [Project Yachiyo Docs](https://yachiyo.zako.ink).

> [!IMPORTANT] 
> Currently, Chinese is the only available documentation language.

## Contact

If you are interested in this project, discussions are welcome.  
You can contact me at `me[at]zako.ink` :>

Also, if you are a user, you can also join these groups to communicate with others. You are welcome to discuss your thoughts with us:  
- Telegram Group: [@project_yachiyo](https://t.me/project_yachiyo)
- QQ Group: [1126376305](https://qm.qq.com/q/u7w1xQ3a2k)

## License
This project is licensed under the [MIT License](LICENSE).

## Acknowledgements

- **Yachiyo Runami** — Yachiyo Runami, a character from the 2026 anime film *[超かぐや姫！(Cosmic Princess Kaguya!)](https://www.cho-kaguyahime.com/)*, released on Netflix, inspired the creation of Project Yachiyo.   
    - The default system prompt is adapted from the character's  original story and persona.  
    - The default profile image and the project icon were created with the assistance of ChatGPT, based on the character's original design and inspired by the visual style of Grok Bot's avatar.
    
    **I sincerely thank the creators of *超かぐや姫！* for creating the character who inspired this project.**
- **Pancake Icon** — The icon [`pancake_icon.png`](/assets/picture/pancake.png) is from [Microsoft Fluent UI Emoji](https://github.com/microsoft/fluentui-emoji), which is licensed under the MIT License.
