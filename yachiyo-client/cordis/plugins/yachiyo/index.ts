import { Service, type Context } from 'cordis'
import { connect, type Config } from './connection.ts'

declare module 'cordis' {
  interface Context {
    yachiyo: Yachiyo
  }
}

interface ToolSpec {
  name: string
  description: string
  parameters: Record<string, unknown>
}

export interface RegisteredTool extends ToolSpec {
  execute(args: unknown): Promise<string>
}

export interface Tool extends ToolSpec {
  execute(args: unknown, signal: AbortSignal): Promise<string>
}

export default class Yachiyo extends Service {
  private readonly tools = new Map<string, RegisteredTool>()
  private readonly connection: ReturnType<typeof connect>

  constructor(ctx: Context, config: Config) {
    super(ctx, 'yachiyo')
    this.connection = connect(config, this.tools)
    ctx.effect(() => this.connection.close)
  }

  tool(tool: Tool) {
    const { name } = tool
    if (!/^[a-zA-Z0-9_]{1,32}$/.test(name)) throw new Error('Invalid tool name: ' + name)
    if (this.tools.has(name)) throw new Error('Duplicate tool: ' + name)

    // Cordis binds this.ctx to the plugin calling ctx.yachiyo.tool().
    const signal = this.ctx.fiber.signal
    this.ctx.effect(() => {
      this.tools.set(name, {
        ...tool,
        execute: args => tool.execute(args, AbortSignal.any([signal, AbortSignal.timeout(15000)])),
      })
      this.connection.sync()
      return () => {
        this.tools.delete(name)
        this.connection.sync()
      }
    })
  }
}
