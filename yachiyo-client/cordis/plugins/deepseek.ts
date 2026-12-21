import type { Context } from 'cordis'

const maxContentLength = 20_000

export default {
  inject: ['yachiyo'],
  apply(ctx: Context, config: { apiKey?: string }) {
    const apiKey = config.apiKey?.trim() ?? ''
    if (!apiKey) {
      console.warn('DeepSeek web tools skipped: set apiKey in cordis.yml')
      return
    }

    async function request(endpoint: string, body: object, signal: AbortSignal) {
      const response = await fetch(`https://api.deepseek.com/v1/tools/${endpoint}`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${apiKey}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
        signal,
      })
      if (!response.ok) {
        const failure = `DeepSeek ${endpoint} failed: HTTP ${response.status}`
        if (response.status !== 400) throw new Error(failure)
        const data = await response.json().catch(() => null)
        const message = data?.error?.message
        throw new Error(typeof message === 'string' && !message.includes(apiKey)
          ? `${failure}: ${message}` : failure)
      }
      return response.json()
    }

    ctx.yachiyo.tool({
      name: 'deepseek_web_search',
      description: 'Search the web for relevant pages. Use deepseek_web_fetch to read a result.',
      parameters: {
        type: 'object',
        properties: { query: { type: 'string', description: 'Search query, supports site:, after: and before:.' } },
        required: ['query'],
      },
      async execute({ query }: { query: string }, signal) {
        const { results } = await request('search', { query, count: 5 }, signal)
        return JSON.stringify(results.map(({ title, url, date, summary, snippet }: SearchResult) =>
          ({ title, url, date, summary: summary || snippet })))
      },
    })

    ctx.yachiyo.tool({
      name: 'deepseek_web_fetch',
      description: 'Read a public HTTP or HTTPS page as Markdown.',
      parameters: {
        type: 'object',
        properties: { url: { type: 'string' } },
        required: ['url'],
      },
      async execute({ url }: { url: string }, signal) {
        const { title, content } = await request('fetch', { url }, signal)
        const text = title ? `${title}\n\n${content}` : content
        return text.length > maxContentLength ? text.slice(0, maxContentLength) + '\n[truncated]' : text
      },
    })
  },
}

interface SearchResult {
  title: string
  url: string
  date: string | null
  summary: string
  snippet: string
}
