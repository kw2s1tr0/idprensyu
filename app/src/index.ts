import { readFile } from 'node:fs/promises'
import { serve } from '@hono/node-server'
import { Hono } from 'hono'

const app = new Hono()
const indexHtml = new URL('../templates/index.html', import.meta.url)

app.get('/', async (c) => {
  return c.html(await readFile(indexHtml, 'utf8'))
})

serve({
  fetch: app.fetch,
  port: 3000
}, (info) => {
  console.log(`Server is running on http://localhost:${info.port}`)
})
