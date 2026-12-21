# Yachiyo Cordis

[English README](README.en.md)

使用 Node.js 24 或以上版本。在当前目录执行 `npm ci`，然后运行 `npm start`。

首次启动会从 `cordis.example.yml` 生成 `cordis.yml`，自动填写 `clientId` 并连接 `ws://localhost:16899/ws/`。
后续启动会沿用已有配置。要连接其他 Gateway，修改 `cordis.yml` 中的 `gateway` 即可。

默认加载 Yachiyo 适配器和 DeepSeek 插件。在本地 `cordis.yml` 的 `deepseek` 项下填写 `config.apiKey`，即可使用 `deepseek_web_search` 搜索网页和 `deepseek_web_fetch` 读取 Markdown 正文。密钥留空时跳过工具注册，设置 `disabled: true` 可禁用整个插件。

已有配置可从 `cordis.example.yml` 复制 `deepseek` 项。搜索词和目标网址会发送给 [DeepSeek](https://api-docs.deepseek.com/zh-cn/guides/search/)，按其规则计费。插件在本机进程内运行，只加载可信代码。

## 暴露工具

新建 `plugins/echo.ts`，声明依赖 `yachiyo` 并注册工具。适配器负责同步工具列表、分发调用和返回结果。

```ts
import type { Context } from 'cordis'

export default {
  inject: ['yachiyo'],
  apply(ctx: Context) {
    ctx.yachiyo.tool({
      name: 'echo',
      description: '原样返回输入参数',
      parameters: { type: 'object' },
      async execute(args) {
        return JSON.stringify(args)
      },
    })
  },
}
```

在 `cordis.yml` 末尾追加以下配置。

```yaml
- id: echo
  name: ./plugins/echo.ts
```

在该项下添加与 `name` 同级的 `disabled: true` 即可卸载插件并撤下工具。配置变更会自动加载，短时间连续保存可能漏掉变更。修改插件源码后请重启。

`execute(args, signal)` 返回字符串。插件卸载或调用满 15 秒时，适配器会发出取消信号。耗时操作应传递或检查 `signal`。
