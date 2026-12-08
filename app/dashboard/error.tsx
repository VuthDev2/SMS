"use client"

import * as React from "react"
import { AlertTriangle, RefreshCw } from "lucide-react"
import { Button } from "@/components/ui/button"
import { Card } from "@/components/ui/card"

export default function DashboardError({
  error,
  reset,
}: {
  error: Error & { digest?: string }
  reset: () => void
}) {
  React.useEffect(() => {
    console.error(error)
  }, [error])

  return (
    <div className="w-full px-4 py-8 sm:px-6 lg:px-8">
      <Card className="mx-auto max-w-lg p-8 text-center">
        <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-full bg-amber-100 text-amber-700 dark:bg-amber-950/40 dark:text-amber-300">
          <AlertTriangle className="h-6 w-6" aria-hidden="true" />
        </div>
        <h2 className="text-lg font-semibold text-slate-900 dark:text-slate-100">This page couldn&apos;t load</h2>
        <p className="mt-2 text-sm text-slate-600 dark:text-slate-300">
          A data request failed or the page hit an unexpected error. Retry, or go back to the dashboard.
        </p>
        {error.digest ? <p className="mt-2 text-xs text-slate-400">Reference: {error.digest}</p> : null}
        <div className="mt-6 flex justify-center gap-2">
          <Button onClick={reset} className="bg-emerald-800 text-white hover:bg-emerald-900">
            <RefreshCw className="h-4 w-4" /> Retry
          </Button>
          <Button variant="outline" asChild>
            <a href="/dashboard">Back to dashboard</a>
          </Button>
        </div>
      </Card>
    </div>
  )
}
