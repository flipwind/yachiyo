import { Buffer } from 'node:buffer'
import type { RegisteredTool } from './index.ts'

type Tools = ReadonlyMap<string, RegisteredTool>

export interface Config {
  gateway: string
  clientId: string
  clientName?: string
  description?: string
}

type ToolCall = { request_id: string, tool_name: string, payload: unknown }

async function call(tools: Tools, data: ToolCall) {
  const { request_id, tool_name, payload } = data
  try {
    const tool = tools.get(tool_name)
    if (!tool) throw new Error('Unknown tool: ' + tool_name)
    const result = await tool.execute(payload)
    return { request_id, ok: true, result }
  } catch (error) {
    return { request_id, ok: false, result: String(error) }
  }
}

export function connect(config: Config, tools: Tools) {
  let socket: WebSocket
  let registered = false
  let stopped = false
  let retry: NodeJS.Timeout | undefined
  let delay = 1000

  function send(category: string, type: string, data: unknown = {}) {
    if (socket.readyState !== WebSocket.OPEN) return
    const message = JSON.stringify({ category, type, data })
    if (Buffer.byteLength(message) > 1 << 20) {
      console.error('%s exceeds the Gateway limit of 1 MiB', type)
      return false
    }
    socket.send(message)
    return true
  }

  function sync() {
    if (!registered) return
    send('tool', 'update_tools', {
      capability: [],
      tools: Array.from(tools.values(), ({ name, description, parameters }) =>
        ({ name, description, parameters })),
    })
  }

  function open() {
    const ws = socket = new WebSocket(config.gateway)
    let heartbeat: NodeJS.Timeout | undefined
    let waiting = false
    const deadline = setTimeout(() => ws.close(), 10000)

    ws.onopen = () => send('connection', 'register', {
      client_type: 'Client',
      client_name: config.clientName ?? 'cordis',
      client_id: config.clientId,
      description: config.description,
    })

    ws.onmessage = event => handleMessage(event).catch(console.error)

    async function handleMessage({ data }: MessageEvent) {
      if (stopped) return
      const msg = JSON.parse(data)
      switch (msg.category + '/' + msg.type) {
        case 'connection/register_success':
          clearTimeout(deadline)
          registered = true
          delay = 1000
          console.info('Registered with Yachiyo')
          sync()
          heartbeat = setInterval(() => {
            if (waiting) return ws.close()
            waiting = true
            send('connection', 'heartbeat')
          }, 15000)
          break
        case 'connection/register_error':
          console.error('Registration rejected:', msg.data.error_type)
          stopped = true
          ws.close()
          break
        case 'connection/heartbeat_respond':
          waiting = false
          break
        case 'tool/update_tools_feedback':
          if (msg.data.status !== 'success') console.warn('Tool registration:', msg.data)
          break
        case 'tool/tool_call': {
          const result = await call(tools, msg.data)
          if (socket === ws && send('tool', 'tool_call_result', result) === false) {
            send('tool', 'tool_call_result', {
              request_id: result.request_id, ok: false, result: 'Tool result exceeds 1 MiB',
            })
          }
          break
        }
      }
    }

    ws.onclose = () => {
      registered = false
      clearTimeout(deadline)
      clearInterval(heartbeat)
      if (stopped) return
      console.warn('Gateway disconnected, retrying in %d ms', delay)
      retry = setTimeout(open, delay)
      delay = Math.min(delay * 2, 30000)
    }
  }

  open()
  return {
    sync,
    close() {
      stopped = true
      clearTimeout(retry)
      if (registered) send('connection', 'offline')
      socket.close()
    },
  }
}
