import { auth } from '@/lib/auth/server'

const handlers = auth.handler()

export const GET: typeof handlers.GET = (request, context) => {
  const url = new URL(request.url)
  if (url.pathname.endsWith('/get-session')) {
    // Cached session responses omit the JWT header required by the Data API.
    url.searchParams.set('disableCookieCache', 'true')
    return handlers.GET(
      new Request(url, { method: request.method, headers: request.headers }),
      context,
    )
  }

  return handlers.GET(request, context)
}

export const { POST, PUT, PATCH, DELETE } = handlers
