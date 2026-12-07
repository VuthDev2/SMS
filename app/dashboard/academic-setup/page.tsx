'use client'

import { FormEvent, useCallback, useEffect, useMemo, useState } from 'react'
import { createClient } from '@/lib/supabase/client'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { LocalizedText } from '@/components/providers/app-preferences'
import { Alert, AlertDescription } from '@/components/ui/alert'
import { Input } from '@/components/ui/input'
import { Spinner } from '@/components/ui/spinner'
import { PageHeader } from '@/components/ui/page-header'
import { Badge } from '@/components/ui/badge'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { ALL_MAJORS } from '@/lib/students-import'

const CURRICULUM_YEARS = [1, 2, 3, 4]

interface RegistrationPeriod {
  id: string
  name: string
  start_at: string
  end_at: string
  is_active: boolean
}

interface DegreeRequirement {
  id: string
  program: string
  course_code: string
  course_name: string | null
  credits: number
  required: boolean
  year_level: number | null
}

const emptyPeriod = { name: '', start_at: '', end_at: '' }
const emptyRequirement = {
  program: 'Software Engineering',
  course_code: '',
  course_name: '',
  credits: '3',
  required: true,
  year_level: '1',
}
const staffRoles = ['ADMIN', 'STAFF', 'HOD']

function scrollToRequirementForm() {
  if (typeof document === 'undefined') return
  document.getElementById('degree-requirement-form')?.scrollIntoView({ behavior: 'smooth', block: 'start' })
}

function toLocalDateTime(value: string) {
  const date = new Date(value)
  return new Date(date.getTime() - date.getTimezoneOffset() * 60_000).toISOString().slice(0, 16)
}

export default function AcademicSetupPage() {
  const [role, setRole] = useState('')
  const [periods, setPeriods] = useState<RegistrationPeriod[]>([])
  const [requirements, setRequirements] = useState<DegreeRequirement[]>([])
  const [selectedProgram, setSelectedProgram] = useState('')
  const [periodDraft, setPeriodDraft] = useState(emptyPeriod)
  const [requirementDraft, setRequirementDraft] = useState(emptyRequirement)
  const [editingPeriodId, setEditingPeriodId] = useState<string | null>(null)
  const [editingRequirementId, setEditingRequirementId] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [message, setMessage] = useState<string | null>(null)

  const loadData = useCallback(async () => {
    setError(null)
    const supabase = createClient()
    const { data: { user }, error: authError } = await supabase.auth.getUser()
    if (authError || !user) {
      setError(authError?.message ?? 'Sign in to manage academic setup.')
      setLoading(false)
      return
    }

    const { data: profile, error: profileError } = await supabase
      .from('users')
      .select('role')
      .eq('id', user.id)
      .single()
    if (profileError || !profile) {
      setError(profileError?.message ?? 'Your user profile could not be found.')
      setLoading(false)
      return
    }
    setRole(profile.role)
    if (!staffRoles.includes(profile.role)) {
      setLoading(false)
      return
    }

    const [periodResult, requirementResult] = await Promise.all([
      supabase.from('registration_periods')
        .select('id, name, start_at, end_at, is_active')
        .order('start_at', { ascending: false }),
      supabase.from('degree_requirements')
        .select('id, program, course_code, course_name, credits, required, year_level')
        .order('program')
        .order('year_level')
        .order('course_code'),
    ])
    if (periodResult.error || requirementResult.error) {
      setError(periodResult.error?.message ?? requirementResult.error?.message ?? 'Could not load academic setup.')
      setLoading(false)
      return
    }
    setPeriods((periodResult.data as RegistrationPeriod[]) ?? [])
    setRequirements((requirementResult.data as DegreeRequirement[]) ?? [])
    setLoading(false)
  }, [])

  useEffect(() => {
    void loadData()
  }, [loadData])

  const savePeriod = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    const start = new Date(periodDraft.start_at)
    const end = new Date(periodDraft.end_at)
    if (!Number.isFinite(start.getTime()) || !Number.isFinite(end.getTime()) || end <= start) {
      setError('The registration period end must be later than its start.')
      return
    }

    setSaving(true)
    setError(null)
    setMessage(null)
    const supabase = createClient()
    const payload = {
      name: periodDraft.name.trim(),
      start_at: start.toISOString(),
      end_at: end.toISOString(),
    }
    const result = editingPeriodId
      ? await supabase.from('registration_periods').update(payload).eq('id', editingPeriodId)
      : await supabase.from('registration_periods').insert(payload)
    if (result.error) {
      setError(result.error.message)
    } else {
      setMessage(editingPeriodId ? 'Registration period updated.' : 'Registration period created.')
      setPeriodDraft(emptyPeriod)
      setEditingPeriodId(null)
      await loadData()
    }
    setSaving(false)
  }

  const activatePeriod = async (period: RegistrationPeriod) => {
    setSaving(true)
    setError(null)
    setMessage(null)
    const supabase = createClient()
    const { error: updateError } = await supabase.rpc('set_registration_period_active', {
      p_period_id: period.id,
      p_is_active: !period.is_active,
    })
    if (updateError) setError(updateError.message)
    else {
      setMessage(period.is_active ? 'Registration period deactivated.' : 'Registration period activated.')
      await loadData()
    }
    setSaving(false)
  }

  const saveRequirement = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    setSaving(true)
    setError(null)
    setMessage(null)
    const supabase = createClient()
    const payload = {
      program: requirementDraft.program.trim(),
      course_code: requirementDraft.course_code.trim().toUpperCase(),
      course_name: requirementDraft.course_name.trim() || null,
      credits: Number(requirementDraft.credits),
      required: requirementDraft.required,
      year_level: requirementDraft.year_level ? Number(requirementDraft.year_level) : null,
    }
    const result = editingRequirementId
      ? await supabase.from('degree_requirements').update(payload).eq('id', editingRequirementId)
      : await supabase.from('degree_requirements').insert(payload)
    if (result.error) {
      setError(result.error.message)
    } else {
      setMessage(editingRequirementId ? 'Curriculum course updated.' : 'Course added to the curriculum.')
      setRequirementDraft({ ...emptyRequirement, program: activeProgram })
      setEditingRequirementId(null)
      await loadData()
    }
    setSaving(false)
  }

  const editPeriod = (period: RegistrationPeriod) => {
    setEditingPeriodId(period.id)
    setPeriodDraft({
      name: period.name,
      start_at: toLocalDateTime(period.start_at),
      end_at: toLocalDateTime(period.end_at),
    })
  }

  const programs = useMemo(() => {
    const known = new Set<string>(ALL_MAJORS)
    requirements.forEach((requirement) => known.add(requirement.program))
    return [...known].sort((a, b) => a.localeCompare(b))
  }, [requirements])

  const activeProgram = programs.includes(selectedProgram) ? selectedProgram : programs[0] ?? ''

  const unassignedCourses = requirements.filter(
    (requirement) => requirement.program === activeProgram && requirement.year_level === null,
  )

  const addRequirementTo = (year: number) => {
    setEditingRequirementId(null)
    setRequirementDraft({ ...emptyRequirement, program: activeProgram, year_level: String(year) })
    scrollToRequirementForm()
  }

  const editRequirement = (requirement: DegreeRequirement) => {
    scrollToRequirementForm()
    setEditingRequirementId(requirement.id)
    setRequirementDraft({
      program: requirement.program,
      course_code: requirement.course_code,
      course_name: requirement.course_name ?? '',
      credits: String(requirement.credits),
      required: requirement.required,
      year_level: requirement.year_level ? String(requirement.year_level) : '1',
    })
  }

  if (loading) return <div className="w-full p-8 text-gray-600"><Spinner className="mr-2 inline-block align-middle" /> Loading academic setup…</div>
  if (!staffRoles.includes(role)) {
    return <div className="w-full px-4 py-5 sm:p-6"><Card className="p-8 text-center text-gray-700">Academic setup is available to staff only.</Card></div>
  }

  return (
    <div className="w-full space-y-4 px-4 py-5 sm:space-y-6 sm:p-6">
      <PageHeader title={<LocalizedText>Academic Setup</LocalizedText>} description="Manage registration windows and the year-by-year curriculum for each program." />
      {error && <Alert variant="destructive" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800"><AlertDescription>{error}</AlertDescription></Alert>}
      {message && <Alert variant="success" className="rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800"><AlertDescription>{message}</AlertDescription></Alert>}

      <section aria-labelledby="registration-periods-heading">
        <h2 id="registration-periods-heading" className="mb-3 text-xl font-semibold text-gray-900">Registration periods</h2>
        <Card className="space-y-4 p-5">
          <form onSubmit={savePeriod} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <Label className="text-sm font-medium text-gray-700">
              Period name
              <Input required maxLength={100} value={periodDraft.name} onChange={(event) => setPeriodDraft({ ...periodDraft, name: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2" />
            </Label>
            <Label className="text-sm font-medium text-gray-700">
              Starts
              <Input required type="datetime-local" value={periodDraft.start_at} onChange={(event) => setPeriodDraft({ ...periodDraft, start_at: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2" />
            </Label>
            <Label className="text-sm font-medium text-gray-700">
              Ends
              <Input required type="datetime-local" value={periodDraft.end_at} onChange={(event) => setPeriodDraft({ ...periodDraft, end_at: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2" />
            </Label>
            <div className="flex items-end gap-2">
              <Button type="submit" disabled={saving} className="bg-green-700 text-white hover:bg-green-800">{saving ? 'Saving…' : editingPeriodId ? 'Save changes' : 'Create period'}</Button>
              {editingPeriodId && <Button type="button" variant="outline" onClick={() => { setEditingPeriodId(null); setPeriodDraft(emptyPeriod) }}>Cancel</Button>}
            </div>
          </form>

          <div className="space-y-2">
            {periods.map((period) => (
              <div key={period.id} className="flex flex-col gap-3 rounded-lg border border-gray-200 p-3 sm:flex-row sm:items-center sm:justify-between">
                <div>
                  <p className="font-medium text-gray-900">{period.name} {period.is_active && <Badge variant="success" className="ml-2">Active</Badge>}</p>
                  <p className="text-sm text-gray-600">{new Date(period.start_at).toLocaleString()} – {new Date(period.end_at).toLocaleString()}</p>
                </div>
                <div className="flex gap-2">
                  <Button type="button" variant="outline" disabled={saving} onClick={() => editPeriod(period)}>Edit</Button>
                  <Button type="button" disabled={saving} onClick={() => void activatePeriod(period)} className={period.is_active ? 'bg-gray-700 text-white hover:bg-gray-800' : 'bg-green-700 text-white hover:bg-green-800'}>
                    {period.is_active ? 'Deactivate' : 'Activate'}
                  </Button>
                </div>
              </div>
            ))}
            {periods.length === 0 && <p className="text-sm text-gray-600">No registration periods have been created.</p>}
          </div>
        </Card>
      </section>

      <section aria-labelledby="degree-requirements-heading">
        <div className="mb-3 flex flex-wrap items-end justify-between gap-3">
          <div>
            <h2 id="degree-requirements-heading" className="text-xl font-semibold text-gray-900">Curriculum</h2>
            <p className="mt-1 text-sm text-gray-600">Course requirements for each program, organised by study year.</p>
          </div>
          <Label className="text-sm font-medium text-gray-700">
            Program
            <Select value={activeProgram} onChange={(event) => setSelectedProgram(event.target.value)} className="mt-1 w-56 rounded-lg border border-gray-300 px-3 py-2">
              {programs.map((program) => <option key={program} value={program}>{program}</option>)}
            </Select>
          </Label>
        </div>

        <div className="grid gap-4 lg:grid-cols-2 xl:grid-cols-4">
          {CURRICULUM_YEARS.map((year) => {
            const courses = requirements.filter(
              (requirement) => requirement.program === activeProgram && requirement.year_level === year,
            )
            const credits = courses.reduce((total, course) => total + course.credits, 0)
            return (
              <Card key={year} className="flex flex-col p-4">
                <div className="flex items-center justify-between gap-2">
                  <h3 className="text-base font-semibold text-gray-900">Year {year}</h3>
                  <Badge variant="secondary">{credits} credits</Badge>
                </div>
                <ul className="mt-3 flex-1 space-y-2">
                  {courses.map((course) => (
                    <li key={course.id} className="rounded-lg border border-gray-200 p-2.5">
                      <div className="flex items-start justify-between gap-2">
                        <div>
                          <p className="text-sm font-semibold text-gray-900">{course.course_code}</p>
                          <p className="text-xs text-gray-600">{course.course_name || 'No title'}</p>
                          <p className="mt-1 text-xs text-gray-500">
                            {course.credits} credits · {course.required ? 'Required' : 'Elective'}
                          </p>
                        </div>
                        <Button type="button" variant="ghost" size="sm" onClick={() => editRequirement(course)} aria-label={`Edit ${course.course_code}`}>
                          Edit
                        </Button>
                      </div>
                    </li>
                  ))}
                  {courses.length === 0 && (
                    <li className="rounded-lg border border-dashed border-gray-200 p-3 text-xs text-gray-500">No courses yet.</li>
                  )}
                </ul>
                <Button type="button" variant="outline" size="sm" className="mt-3 w-full" onClick={() => addRequirementTo(year)}>
                  Add course
                </Button>
              </Card>
            )
          })}
        </div>

        {unassignedCourses.length > 0 && (
          <Card className="mt-4 p-4">
            <h3 className="text-base font-semibold text-gray-900">Year not set</h3>
            <ul className="mt-3 space-y-2">
              {unassignedCourses.map((course) => (
                <li key={course.id} className="flex items-start justify-between gap-2 rounded-lg border border-gray-200 p-2.5">
                  <div>
                    <p className="text-sm font-semibold text-gray-900">{course.course_code}</p>
                    <p className="text-xs text-gray-600">{course.course_name || 'No title'} · {course.credits} credits</p>
                  </div>
                  <Button type="button" variant="ghost" size="sm" onClick={() => editRequirement(course)} aria-label={`Edit ${course.course_code}`}>Edit</Button>
                </li>
              ))}
            </ul>
          </Card>
        )}

        <Card id="degree-requirement-form" className="mt-4 space-y-4 p-5">
          <h3 className="text-base font-semibold text-gray-900">
            {editingRequirementId ? 'Edit curriculum course' : 'Add a course'}
          </h3>
          <form onSubmit={saveRequirement} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <Label className="text-sm font-medium text-gray-700">
              Program
              <Select required value={requirementDraft.program} onChange={(event) => setRequirementDraft({ ...requirementDraft, program: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2">
                {programs.map((program) => <option key={program} value={program}>{program}</option>)}
              </Select>
            </Label>
            <Label className="text-sm font-medium text-gray-700">
              Course code
              <Input required maxLength={30} value={requirementDraft.course_code} onChange={(event) => setRequirementDraft({ ...requirementDraft, course_code: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2" />
            </Label>
            <Label className="text-sm font-medium text-gray-700 lg:col-span-2">
              Course name
              <Input maxLength={120} value={requirementDraft.course_name} onChange={(event) => setRequirementDraft({ ...requirementDraft, course_name: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2" />
            </Label>
            <Label className="text-sm font-medium text-gray-700">
              Study year
              <Select required value={requirementDraft.year_level} onChange={(event) => setRequirementDraft({ ...requirementDraft, year_level: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2">
                {CURRICULUM_YEARS.map((year) => <option key={year} value={String(year)}>Year {year}</option>)}
              </Select>
            </Label>
            <Label className="text-sm font-medium text-gray-700">
              Credits
              <Input required type="number" min="1" step="1" value={requirementDraft.credits} onChange={(event) => setRequirementDraft({ ...requirementDraft, credits: event.target.value })} className="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2" />
            </Label>
            <Label className="flex items-center gap-2 text-sm font-medium text-gray-700">
              <Input type="checkbox" checked={requirementDraft.required} onChange={(event) => setRequirementDraft({ ...requirementDraft, required: event.target.checked })} />
              Required course
            </Label>
            <div className="flex gap-2 sm:col-span-2 lg:col-span-4">
              <Button type="submit" disabled={saving} className="bg-green-700 text-white hover:bg-green-800">{saving ? 'Saving…' : editingRequirementId ? 'Save changes' : 'Add requirement'}</Button>
              {editingRequirementId && <Button type="button" variant="outline" onClick={() => { setEditingRequirementId(null); setRequirementDraft(emptyRequirement) }}>Cancel</Button>}
            </div>
          </form>

        </Card>
      </section>
    </div>
  )
}
