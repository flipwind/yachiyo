# Yachiyo Cordis

[中文文档](README.md)

Use Node.js 24 or later. Run `npm ci` in this directory, then run `npm start`.

On first launch, the client creates `cordis.yml` from `cordis.example.yml`, generates a UUID for `clientId`, and connects to `ws://localhost:16899/ws/`. Subsequent launches reuse your configuration. To connect to another Gateway, edit `gateway` in `cordis.yml`.

The client loads the Yachiyo adapter and the DeepSeek plugin by default. Set `config.apiKey` under `deepseek` in your local `cordis.yml` to enable `deepseek_web_search` for web searches and `deepseek_web_fetch` for reading pages as Markdown. A blank key skips tool registration. Set `disabled: true` to disable the plugin entirely.

If your existing configuration lacks the `deepseek` entry, copy it from `cordis.example.yml`. The plugin sends search queries and target URLs to [DeepSeek](https://api-docs.deepseek.com/guides/search/). DeepSeek's pricing applies. Plugins run in the client process, so load only code you trust.

## Expose a tool

Create `plugins/echo.ts`, declare a dependency on `yachiyo`, and register a tool. The adapter keeps the tool list in sync, dispatches calls, and returns results.

```ts
import type { Context } from 'cordis'

export default {
  inject: ['yachiyo'],
  apply(ctx: Context) {
    ctx.yachiyo.tool({
      name: 'echo',
      description: 'Return the input arguments unchanged.',
      parameters: { type: 'object' },
      async execute(args) {
        return JSON.stringify(args)
      },
    })
  },
}
```

Append this entry to `cordis.yml`.

```yaml
- id: echo
  name: ./plugins/echo.ts
```

To unload the plugin and unregister its tool, add `disabled: true` at the same indentation level as `name`. Configuration changes reload automatically, though rapid successive saves can be missed. Restart the client after editing plugin source code.

`execute(args, signal)` returns a string. The adapter signals cancellation when the plugin unloads or a call reaches 15 seconds. Long-running operations should check `signal` or pass it to the underlying API.
