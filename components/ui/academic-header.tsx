import * as React from 'react'
import { CalendarDays } from 'lucide-react'

import { cn } from '@/lib/utils'

interface AcademicHeaderProps {
  eyebrow?: React.ReactNode
  title: React.ReactNode
  description?: React.ReactNode
  actions?: React.ReactNode
  meta?: React.ReactNode
  className?: string
}

function AcademicHeader({ eyebrow, title, description, actions, meta, className }: AcademicHeaderProps) {
  return (
    <header className={cn('mb-4 flex flex-col gap-3 border-b border-slate-200/80 pb-4 sm:mb-6 sm:gap-5 sm:pb-6 md:flex-row md:items-end md:justify-between dark:border-slate-800', className)}>
      <div className="min-w-0">
        {eyebrow ? (
          <p className="mb-1.5 flex flex-wrap items-center gap-x-2 gap-y-1 text-[11px] font-semibold uppercase tracking-[0.18em] text-emerald-800 dark:text-emerald-300">
            <span className="h-1.5 w-1.5 rounded-full bg-emerald-600" />
            {eyebrow}
          </p>
        ) : null}
        <h1 className="text-[26px] font-semibold leading-tight tracking-[-0.03em] text-slate-900 sm:text-[2rem] dark:text-slate-100">{title}</h1>
        {description ? <p className="mt-1.5 max-w-3xl text-sm leading-5 text-slate-600 sm:leading-6 dark:text-slate-400">{description}</p> : null}
      </div>
      {(actions || meta) ? (
        <div className="flex shrink-0 flex-col items-stretch gap-2 sm:flex-row sm:items-center">
          {meta}
          {actions}
        </div>
      ) : null}
    </header>
  )
}

interface AcademicMetaCardProps {
  label?: string
  value: React.ReactNode
  detail?: React.ReactNode
  icon?: typeof CalendarDays
}

function AcademicMetaCard({ label, value, detail, icon: Icon = CalendarDays }: AcademicMetaCardProps) {
  return (
    <div className="flex items-center gap-2.5 rounded-xl border border-slate-200/80 bg-white px-3 py-2.5 shadow-[0_1px_2px_rgba(15,23,42,0.03)] sm:gap-3 sm:px-4 sm:py-3 dark:border-slate-800 dark:bg-slate-900">
      <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-emerald-50 text-emerald-800 sm:h-10 sm:w-10 dark:bg-emerald-950/60 dark:text-emerald-300">
        <Icon className="h-4 w-4 sm:h-5 sm:w-5" />
      </span>
      <div className="min-w-0">
        {label ? <p className="text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">{label}</p> : null}
        <p className="truncate text-sm font-semibold text-slate-900 dark:text-slate-100">{value}</p>
        {detail ? <p className="truncate text-xs text-slate-500 dark:text-slate-400">{detail}</p> : null}
      </div>
    </div>
  )
}

export { AcademicHeader, AcademicMetaCard }
