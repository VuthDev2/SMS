import * as React from "react"

import { cn } from "@/lib/utils"

interface EmptyStateProps extends Omit<React.HTMLAttributes<HTMLDivElement>, 'title'> {
  icon?: React.ReactNode
  title: React.ReactNode
  description?: React.ReactNode
  action?: React.ReactNode
}

function EmptyState({ icon, title, description, action, className, ...props }: EmptyStateProps) {
  return (
    <div className={cn("flex flex-col items-center justify-center gap-4 px-6 py-16 text-center", className)} {...props}>
      {icon ? <div className="flex h-14 w-14 items-center justify-center rounded-2xl bg-slate-100 text-slate-500 dark:bg-slate-800 dark:text-slate-300">{icon}</div> : null}
      <div className="space-y-1.5">
        <p className="text-lg font-semibold text-slate-900 dark:text-foreground">{title}</p>
        {description ? <p className="mx-auto max-w-md text-sm leading-relaxed text-slate-500 dark:text-muted-foreground">{description}</p> : null}
      </div>
      {action ? <div className="mt-2">{action}</div> : null}
    </div>
  )
}

export { EmptyState }
