import { z } from "zod"

const serverSchema = z.object({
  NEON_AUTH_COOKIE_SECRET: z.string().min(32).optional(),
  NEXT_PUBLIC_NEON_DATA_API_URL: z.string().url().optional(),
  AWS_ACCESS_KEY_ID: z.string().optional(),
  AWS_SECRET_ACCESS_KEY: z.string().optional(),
  AWS_REGION: z.string().optional(),
  LEAVE_DOCUMENTS_BUCKET: z.string().optional(),
})

const clientSchema = z.object({
  NEXT_PUBLIC_NEON_DATA_API_URL: z.string().optional(),
})

export type ServerEnv = z.infer<typeof serverSchema>
export type ClientEnv = z.infer<typeof clientSchema>

function parse<T extends z.ZodTypeAny>(schema: T, source: Record<string, string | undefined>, label: string): z.infer<T> {
  const result = schema.safeParse(source)
  if (!result.success) {
    console.warn(`[env] ${label} validation warnings:`, result.error.flatten().fieldErrors)
    return source as z.infer<T>
  }
  return result.data
}

export const serverEnv: ServerEnv = parse(
  serverSchema,
  {
    NEON_AUTH_COOKIE_SECRET: process.env.NEON_AUTH_COOKIE_SECRET,
    NEXT_PUBLIC_NEON_DATA_API_URL: process.env.NEXT_PUBLIC_NEON_DATA_API_URL,
    AWS_ACCESS_KEY_ID: process.env.AWS_ACCESS_KEY_ID,
    AWS_SECRET_ACCESS_KEY: process.env.AWS_SECRET_ACCESS_KEY,
    AWS_REGION: process.env.AWS_REGION,
    LEAVE_DOCUMENTS_BUCKET: process.env.LEAVE_DOCUMENTS_BUCKET,
  },
  "server",
)

export const clientEnv: ClientEnv = parse(
  clientSchema,
  { NEXT_PUBLIC_NEON_DATA_API_URL: process.env.NEXT_PUBLIC_NEON_DATA_API_URL },
  "client",
)

export function assertServerEnv(keys: (keyof ServerEnv)[]) {
  const missing = keys.filter((key) => !serverEnv[key])
  if (missing.length > 0) {
    throw new Error(`Missing required environment variables: ${missing.join(", ")}`)
  }
}
