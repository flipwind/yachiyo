import { randomUUID } from 'node:crypto'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { Context } from 'cordis'
import Fs from '@cordisjs/fs'
import NodeFs from '@cordisjs/fs-node'
import Include from '@cordisjs/include'
import { Spec } from '@cordisjs/spec'

const configPath = './cordis.yml'
if (!existsSync(configPath)) {
  const template = readFileSync(new URL('./cordis.example.yml', import.meta.url), 'utf8')
  writeFileSync(configPath, template.replace('replace-with-a-uuid', randomUUID()), { flag: 'wx' })
}

const ctx = new Context()

async function stop() {
  await ctx.fiber.dispose()
}

process.once('SIGINT', stop)
process.once('SIGTERM', stop)

try {
  await ctx.use(Fs)
  await ctx.use(NodeFs)
  const include = await ctx.use(Include, { path: configPath, watch: true })
  await include.ctx[Spec.hostKey]?.settle?.()
} catch (error) {
  await stop()
  throw error
}
