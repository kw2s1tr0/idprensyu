import { randomBytes } from 'node:crypto'
import { readFile } from 'node:fs/promises'
import { serve } from '@hono/node-server'
import { Hono } from 'hono'
import { deleteCookie, getSignedCookie, setSignedCookie } from 'hono/cookie'
import * as oidc from 'openid-client'

const app = new Hono()
const loginCookieSecret = randomBytes(32).toString('hex')

function discoverKeycloak(clientSecret?: string) {
  return oidc.discovery(
    new URL('http://localhost:8080/realms/group-sso'),
    'intranet-portal',
    clientSecret,
    clientSecret ? oidc.ClientSecretPost(clientSecret) : undefined,
    {
      execute: [oidc.allowInsecureRequests, oidc.enableNonRepudiationChecks],
      [oidc.customFetch](url, { body, ...options }) {
        // Keep the public issuer for validation and connect over Compose DNS.
        const endpoint = new URL(url)
        if (endpoint.origin !== 'http://localhost:8080') {
          throw new Error('Unexpected Keycloak endpoint origin')
        }
        return fetch(new URL(endpoint.pathname + endpoint.search, 'http://keycloak:8080'), {
          ...options,
          body: body instanceof Uint8Array ? Uint8Array.from(body) : body,
        })
      },
    },
  )
}

app.get('/', async (c) => {
  return c.html(await readFile(new URL('../templates/index.html', import.meta.url), 'utf8'))
})

app.get('/login', async (c) => {
  let oidcConfig: oidc.Configuration
  try {
    oidcConfig = await discoverKeycloak()
  } catch {
    return c.text('Keycloak の設定を取得できませんでした。group-sso Realm を確認してください。', 502)
  }

  const state = oidc.randomState()
  const nonce = oidc.randomNonce()
  const verifier = oidc.randomPKCECodeVerifier()
  const url = oidc.buildAuthorizationUrl(oidcConfig, {
    redirect_uri: 'http://localhost:3000/callback',
    scope: 'openid',
    state,
    nonce,
    code_challenge: await oidc.calculatePKCECodeChallenge(verifier),
    code_challenge_method: 'S256',
  })

  await setSignedCookie(c, 'oidc_login', JSON.stringify({ state, nonce, verifier }), loginCookieSecret, {
    path: '/callback',
    httpOnly: true,
    sameSite: 'Lax',
    maxAge: 300,
  })
  c.header('Cache-Control', 'no-store')
  return c.redirect(url.href)
})

app.get('/callback', async (c) => {
  c.header('Cache-Control', 'no-store')
  const login = await getSignedCookie(c, loginCookieSecret, 'oidc_login')
  if (!login) return c.text('トップページからログインをやり直してください。', 400)

  const { state, nonce, verifier } = JSON.parse(login)
  if (c.req.query('state') !== state) return c.text('ログイン要求を確認できませんでした。', 400)

  const clientSecret = process.env.KEYCLOAK_CLIENT_SECRET
  if (!clientSecret) return c.text('KEYCLOAK_CLIENT_SECRET を設定してください。', 503)

  deleteCookie(c, 'oidc_login', { path: '/callback' })
  try {
    const oidcConfig = await discoverKeycloak(clientSecret)
    const callbackUrl = new URL('http://localhost:3000/callback')
    callbackUrl.search = new URL(c.req.url).search
    const tokens = await oidc.authorizationCodeGrant(oidcConfig, callbackUrl, {
      expectedState: state,
      expectedNonce: nonce,
      pkceCodeVerifier: verifier,
    })
    const employeeId = tokens.claims()?.['employee-id']
    if (typeof employeeId !== 'string') return c.text('社員 ID を取得できませんでした。', 403)
    return c.text(`ログインに成功しました。社員 ID ${employeeId}`)
  } catch {
    return c.text('ログインを完了できませんでした。トップページからやり直してください。', 400)
  }
})

serve({
  fetch: app.fetch,
  port: 3000
}, (info) => {
  console.log(`Server is running on http://localhost:${info.port}`)
})
