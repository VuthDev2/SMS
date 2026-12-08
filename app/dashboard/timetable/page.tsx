'use client'

import { FormEvent, useCallback, useEffect, useMemo, useState } from 'react'
import { BookOpen, CalendarDays, Clock3, MapPin, Pencil } from 'lucide-react'
import { createClient } from '@/lib/supabase/client'
import { AcademicHeader } from '@/components/ui/academic-header'
import { Alert, AlertDescription } from '@/components/ui/alert'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { Spinner } from '@/components/ui/spinner'
import { LocalizedText } from '@/components/providers/app-preferences'
import { firstRelation, type Relationship } from '@/lib/supabase/relations'

interface ClassOption {
  id: string
  course_code: string
  course_name: string
  semester: string
}

interface ScheduleRow {
  id: string
  class_id: string
  schedule_date: string
  time_start: string
  time_end: string
  room: string | null
  classes?: Relationship<{ course_code: string; course_name: string; semester: string }>
}

interface AcademicTerm {
  name: string
  starts_on: string
  ends_on: string
}

const emptyDraft = { class_id: '', schedule_date: '', time_start: '', time_end: '', room: '' }
const staffRoles = ['ADMIN', 'STAFF', 'HOD']

function formatLongDate(value: string) {
  return new Date(`${value}T00:00:00`).toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })
}

function formatTermDate(value: string) {
  const date = new Date(`${value}T00:00:00`)
  return `${date.getDate()} ${date.toLocaleDateString('en-US', { month: 'short' })} ${date.getFullYear()}`
}

function formatTime(value: string) {
  return value.slice(0, 5)
}

export default function TimetablePage() {
  const [role, setRole] = useState('')
  const [classes, setClasses] = useState<ClassOption[]>([])
  const [rows, setRows] = useState<ScheduleRow[]>([])
  const [term, setTerm] = useState<AcademicTerm | null>(null)
  const [draft, setDraft] = useState(emptyDraft)
  const [editingId, setEditingId] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [message, setMessage] = useState<string | null>(null)

  const loadData = useCallback(async () => {
    const supabase = createClient()
    const { data: { user }, error: authError } = await supabase.auth.getUser()
    if (authError || !user) {
      setError(authError?.message ?? 'Sign in to view your timetable.')
      setLoading(false)
      return
    }

    const { data: profile, error: profileError } = await supabase.from('users').select('role').eq('id', user.id).single()
    if (profileError || !profile) {
      setError(profileError?.message ?? 'Your user profile could not be found.')
      setLoading(false)
      return
    }
    setRole(profile.role)

    const { data: termData } = await supabase
      .from('academic_terms')
      .select('name, starts_on, ends_on')
      .eq('is_current', true)
      .maybeSingle()
    if (termData) setTerm(termData as AcademicTerm)

    let classIds: string[] = []
    let classOptions: ClassOption[] = []
    if (profile.role === 'STUDENT') {
      const { data: student, error: studentError } = await supabase.from('students').select('id').eq('user_id', user.id).single()
      if (studentError || !student) {
        setError(studentError?.message ?? 'No student profile is linked to your account.')
        setLoading(false)
        return
      }
      const { data: enrollments, error: enrollmentError } = await supabase
        .from('class_enrollments').select('class_id').eq('student_id', student.id).eq('status', 'ENROLLED')
      if (enrollmentError) {
        setError(enrollmentError.message)
        setLoading(false)
        return
      }
      classIds = (enrollments ?? []).map((enrollment) => enrollment.class_id)
    } else {
      let classQuery = supabase.from('classes').select('id, course_code, course_name, semester').order('course_code')
      if (profile.role === 'LECTURER') {
        const { data: lecturer, error: lecturerError } = await supabase.from('lecturers').select('id').eq('user_id', user.id).single()
        if (lecturerError || !lecturer) {
          setError(lecturerError?.message ?? 'No lecturer profile is linked to your account.')
          setLoading(false)
          return
        }
        classQuery = classQuery.eq('lecturer_id', lecturer.id)
      } else if (!staffRoles.includes(profile.role)) {
        setRows([])
        setLoading(false)
        return
      }
      const { data: classData, error: classError } = await classQuery
      if (classError) {
        setError(classError.message)
        setLoading(false)
        return
      }
      classOptions = (classData as ClassOption[]) ?? []
      classIds = classOptions.map((item) => item.id)
      setClasses(classOptions)
    }

    if (classIds.length === 0) {
      setRows([])
      setLoading(false)
      return
    }
    const { data, error: queryError } = await supabase
      .from('class_schedule')
      .select('id, class_id, schedule_date, time_start, time_end, room, classes(course_code, course_name, semester)')
      .in('class_id', classIds)
      .order('schedule_date', { ascending: true })
      .order('time_start', { ascending: true })
    if (queryError) setError(queryError.message)
    else setRows((data as ScheduleRow[]) ?? [])
    setLoading(false)
  }, [])

  useEffect(() => {
    void loadData()
  }, [loadData])

  const saveSchedule = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    if (draft.time_end <= draft.time_start) {
      setError('The end time must be later than the start time.')
      return
    }
    setSaving(true)
    setError(null)
    setMessage(null)
    const supabase = createClient()
    const { error: saveError } = await supabase.rpc('manage_class_schedule', {
      p_schedule_id: editingId,
      p_class_id: draft.class_id,
      p_schedule_date: draft.schedule_date,
      p_time_start: draft.time_start,
      p_time_end: draft.time_end,
      p_room: draft.room.trim() || null,
    })
    if (saveError) {
      setError(saveError.message)
    } else {
      setMessage(editingId ? 'Class schedule updated.' : 'Class schedule created.')
      setDraft(emptyDraft)
      setEditingId(null)
      await loadData()
    }
    setSaving(false)
  }

  const editSchedule = (row: ScheduleRow) => {
    setEditingId(row.id)
    setDraft({
      class_id: row.class_id,
      schedule_date: row.schedule_date,
      time_start: row.time_start.slice(0, 5),
      time_end: row.time_end.slice(0, 5),
      room: row.room ?? '',
    })
  }

  const canManage = staffRoles.includes(role) || role === 'LECTURER'

  const groupedRows = useMemo(() => {
    const groups = new Map<string, ScheduleRow[]>()
    rows.forEach((row) => {
      const group = groups.get(row.schedule_date) ?? []
      group.push(row)
      groups.set(row.schedule_date, group)
    })
    return [...groups.entries()].sort(([a], [b]) => a.localeCompare(b))
  }, [rows])

  const todayIso = new Date().toLocaleDateString('en-CA')
  const upcomingSessions = rows.filter((row) => row.schedule_date >= todayIso).length
  const todaySessions = rows.filter((row) => row.schedule_date === todayIso).length
  const roomsBooked = new Set(rows.map((row) => row.room).filter(Boolean)).size

  const statCards = [
    { label: 'Scheduled sessions', value: String(rows.length), helper: term ? term.name : 'All timetable entries', icon: CalendarDays },
    { label: 'Upcoming sessions', value: String(upcomingSessions), helper: 'From today onward', icon: Clock3 },
    { label: 'Today', value: String(todaySessions), helper: todaySessions === 0 ? 'No classes scheduled' : 'Sessions on the timetable', icon: BookOpen },
    { label: 'Rooms booked', value: String(roomsBooked), helper: 'Teaching spaces in use', icon: MapPin },
  ]

  if (loading) {
    return <div className="w-full px-4 py-5 sm:px-6 sm:py-8 lg:px-8"><div className="flex items-center gap-2 py-10 text-sm text-slate-600 dark:text-slate-400"><Spinner /> Loading timetable…</div></div>
  }

  return (
    <div className="w-full px-4 py-5 sm:px-6 sm:py-8 lg:px-8">
      <AcademicHeader
        title={<LocalizedText>Timetable</LocalizedText>}
        description={canManage ? 'Scheduled class meetings for the current teaching period.' : 'Your scheduled class meetings for the current teaching period.'}
      />

      <div className="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
        {statCards.map((stat) => {
          const Icon = stat.icon
          return (
            <Card key={stat.label} className="p-3.5 sm:p-5">
              <div className="flex items-start justify-between gap-3">
                <p className="text-xs font-medium sm:text-[13px] text-slate-600 dark:text-slate-400">{stat.label}</p>
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-emerald-50 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
                  <Icon className="h-4 w-4" />
                </span>
              </div>
              <p className="mt-2 text-2xl font-semibold leading-none sm:text-[1.75rem] tracking-tight text-slate-900 dark:text-slate-100">{stat.value}</p>
              <p className="mt-1.5 text-[11px] leading-4 sm:mt-2 sm:text-xs sm:leading-5 text-slate-500 dark:text-slate-400">{stat.helper}</p>
            </Card>
          )
        })}
      </div>

      {error && <Alert variant="destructive" className="mt-5 rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800 dark:border-red-900 dark:bg-red-950/40"><AlertDescription>{error}</AlertDescription></Alert>}
      {message && <Alert variant="success" className="mt-5 rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800 dark:border-green-900 dark:bg-green-950/40"><AlertDescription>{message}</AlertDescription></Alert>}

      {canManage && (
        <Card className="mt-5 p-5">
          <div className="flex items-start gap-3">
            <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-emerald-50 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
              <CalendarDays className="h-[18px] w-[18px]" />
            </span>
            <div>
              <h2 className="text-[15px] font-semibold text-slate-900 dark:text-slate-100">{editingId ? 'Edit class schedule' : 'Add class schedule'}</h2>
              <p className="mt-0.5 text-xs text-slate-500 dark:text-slate-400">Schedule a dated meeting for an existing course section.</p>
            </div>
          </div>
          <form onSubmit={saveSchedule} className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-6">
            <div className="lg:col-span-2">
              <Label htmlFor="schedule-class" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Class</Label>
              <Select id="schedule-class" required value={draft.class_id} onChange={(event) => setDraft({ ...draft, class_id: event.target.value })}>
                <option value="">Select a class</option>
                {classes.map((item) => <option key={item.id} value={item.id}>{item.course_code} · {item.course_name}</option>)}
              </Select>
            </div>
            <div>
              <Label htmlFor="schedule-date" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Date</Label>
              <Input id="schedule-date" required type="date" value={draft.schedule_date} onChange={(event) => setDraft({ ...draft, schedule_date: event.target.value })} />
            </div>
            <div>
              <Label htmlFor="schedule-start" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Start time</Label>
              <Input id="schedule-start" required type="time" value={draft.time_start} onChange={(event) => setDraft({ ...draft, time_start: event.target.value })} />
            </div>
            <div>
              <Label htmlFor="schedule-end" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">End time</Label>
              <Input id="schedule-end" required type="time" value={draft.time_end} onChange={(event) => setDraft({ ...draft, time_end: event.target.value })} />
            </div>
            <div>
              <Label htmlFor="schedule-room" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Room</Label>
              <Input id="schedule-room" maxLength={80} value={draft.room} onChange={(event) => setDraft({ ...draft, room: event.target.value })} placeholder="e.g. B-204" />
            </div>
            <div className="flex items-end gap-2 sm:col-span-2 lg:col-span-6">
              <Button type="submit" disabled={saving || classes.length === 0} className="bg-emerald-800 text-white hover:bg-emerald-900">{saving ? 'Saving…' : editingId ? 'Save changes' : 'Add schedule'}</Button>
              {editingId && <Button type="button" variant="outline" onClick={() => { setEditingId(null); setDraft(emptyDraft) }}>Cancel</Button>}
            </div>
          </form>
        </Card>
      )}

      <div className="mt-4 sm:mt-6 flex items-end justify-between gap-3">
        <div>
          <h2 className="text-[15px] font-semibold text-slate-900 dark:text-slate-100">Scheduled sessions</h2>
          <p className="mt-0.5 text-xs text-slate-500 dark:text-slate-400">{rows.length} {rows.length === 1 ? 'session' : 'sessions'} on the timetable</p>
        </div>
      </div>

      {rows.length === 0 ? (
        <Card className="mt-4 p-10 text-center">
          <p className="text-sm font-medium text-slate-800 dark:text-slate-200">No scheduled classes yet</p>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            {canManage ? 'Add the first session using the form above.' : 'Sessions will appear here once they are published.'}
          </p>
        </Card>
      ) : (
        <div className="mt-4 space-y-4 sm:space-y-5">
          {groupedRows.map(([date, sessions]) => (
            <section key={date}>
              <div className="flex items-center justify-between gap-3 border-b border-slate-200/80 pb-2 dark:border-slate-800">
                <div className="flex items-baseline gap-3">
                  <h3 className="text-sm font-semibold text-slate-900 dark:text-slate-100">{formatLongDate(date)}</h3>
                  {date === todayIso && <Badge variant="info">Today</Badge>}
                </div>
                <span className="text-[11px] text-slate-500 dark:text-slate-400">{sessions.length} {sessions.length === 1 ? 'session' : 'sessions'}</span>
              </div>
              <div className="mt-3 space-y-2">
                {sessions.map((row) => {
                  const classInfo = firstRelation(row.classes)
                  return (
                    <Card key={row.id} className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between">
                      <div className="flex min-w-0 items-start gap-3">
                        <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-emerald-50 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
                          <Clock3 className="h-5 w-5" />
                        </span>
                        <div className="min-w-0">
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="rounded-md bg-slate-100 px-2 py-0.5 font-mono text-[11px] font-semibold text-slate-600 dark:bg-slate-800 dark:text-slate-300">
                              {classInfo?.course_code ?? 'Course'}
                            </span>
                            <p className="truncate text-[14px] font-medium text-slate-900 dark:text-slate-100">{classInfo?.course_name ?? 'Untitled course'}</p>
                          </div>
                          <p className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-xs text-slate-500 dark:text-slate-400">
                            <span className="font-medium text-slate-700 dark:text-slate-300">{formatTime(row.time_start)} – {formatTime(row.time_end)}</span>
                            <span aria-hidden="true">·</span>
                            <span>{row.room || 'Room TBA'}</span>
                            {classInfo?.semester && <><span aria-hidden="true">·</span><span>{classInfo.semester}</span></>}
                          </p>
                        </div>
                      </div>
                      {canManage && (
                        <Button type="button" variant="outline" size="sm" onClick={() => editSchedule(row)} aria-label={`Edit schedule for ${classInfo?.course_code ?? 'class'}`}>
                          <Pencil className="h-3.5 w-3.5" />
                          Edit
                        </Button>
                      )}
                    </Card>
                  )
                })}
              </div>
            </section>
          ))}
        </div>
      )}
    </div>
  )
}
