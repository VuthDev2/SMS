'use client'

import { FormEvent, useCallback, useEffect, useMemo, useState } from 'react'
import { BookOpen, Gauge, GraduationCap, UserPlus, Users } from 'lucide-react'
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

interface CourseClass {
  id: string
  course_code: string
  course_name: string
  semester: string
  capacity: number
  lecturer_id: string | null
  lecturer: Relationship<{ user: Relationship<{ full_name: string }> }>
}

interface StudentOption {
  id: string
  student_id_number: string | null
  user: Relationship<{ full_name: string }>
}

interface LecturerOption {
  id: string
  user: Relationship<{ full_name: string }>
}

interface Enrollment {
  class_id: string
  status: string
}

interface AcademicTerm {
  name: string
  starts_on: string
  ends_on: string
}

function formatDate(value: string) {
  const date = new Date(`${value}T00:00:00`)
  return `${date.getDate()} ${date.toLocaleDateString('en-US', { month: 'short' })} ${date.getFullYear()}`
}

export default function CoursesPage() {
  const [classes, setClasses] = useState<CourseClass[]>([])
  const [students, setStudents] = useState<StudentOption[]>([])
  const [lecturers, setLecturers] = useState<LecturerOption[]>([])
  const [enrollments, setEnrollments] = useState<Enrollment[]>([])
  const [term, setTerm] = useState<AcademicTerm | null>(null)
  const [role, setRole] = useState('')
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [message, setMessage] = useState<string | null>(null)
  const [courseForm, setCourseForm] = useState({ course_code: '', course_name: '', semester: '', capacity: '40', lecturer_id: '' })
  const [enrollmentForm, setEnrollmentForm] = useState({ class_id: '', student_id: '' })

  const loadData = useCallback(async () => {
    setError(null)
    const supabase = createClient()
    const { data: { user } } = await supabase.auth.getUser()
    if (!user) {
      setError('Sign in to view courses.')
      setLoading(false)
      return
    }

    const { data: profile, error: profileError } = await supabase.from('users').select('role').eq('id', user.id).single()
    if (profileError || !profile) {
      setError(profileError?.message || 'Profile not found.')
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

    let query = supabase
      .from('classes')
      .select('id, course_code, course_name, semester, capacity, lecturer_id, lecturer:lecturers(user:users(full_name))')
      .order('semester', { ascending: false })

    if (profile.role === 'STUDENT') {
      const { data: student, error: studentError } = await supabase
        .from('students')
        .select('id')
        .eq('user_id', user.id)
        .single()
      if (studentError || !student) {
        setError(studentError?.message || 'Student profile not found.')
        setLoading(false)
        return
      }
      const { data: studentEnrollments, error: enrollmentError } = await supabase
        .from('class_enrollments')
        .select('class_id')
        .eq('student_id', student.id)
        .eq('status', 'ENROLLED')
      if (enrollmentError) {
        setError(enrollmentError.message)
        setLoading(false)
        return
      }
      const classIds = (studentEnrollments ?? []).map((enrollment) => enrollment.class_id)
      setEnrollments(classIds.map((classId) => ({ class_id: classId, status: 'ENROLLED' })))
      if (classIds.length === 0) {
        setClasses([])
        setLoading(false)
        return
      }
      query = query.in('id', classIds)
    } else if (profile.role === 'LECTURER') {
      const { data: lecturer, error: lecturerError } = await supabase.from('lecturers').select('id').eq('user_id', user.id).single()
      if (lecturerError || !lecturer) {
        setError(lecturerError?.message || 'Lecturer profile not found.')
        setLoading(false)
        return
      }
      query = query.eq('lecturer_id', lecturer.id)
    }

    const { data: classData, error: classError } = await query
    if (classError) {
      setError(classError.message)
      setLoading(false)
      return
    }
    const classRows = (classData as CourseClass[]) ?? []
    setClasses(classRows)
    setEnrollmentForm((current) => ({ ...current, class_id: current.class_id || classRows[0]?.id || '' }))

    if (['ADMIN', 'STAFF', 'HOD'].includes(profile.role)) {
      const [studentResult, lecturerResult, enrollmentResult] = await Promise.all([
        supabase.from('students').select('id, student_id_number, user:users(full_name)').order('student_id_number'),
        supabase.from('lecturers').select('id, user:users(full_name)'),
        supabase.from('class_enrollments').select('class_id, status'),
      ])
      const queryError = studentResult.error || lecturerResult.error || enrollmentResult.error
      if (queryError) setError(queryError.message)
      else {
        setStudents((studentResult.data as StudentOption[]) ?? [])
        setLecturers((lecturerResult.data as LecturerOption[]) ?? [])
        setEnrollments((enrollmentResult.data as Enrollment[]) ?? [])
      }
    } else if (profile.role === 'LECTURER' && classRows.length > 0) {
      const { data: sectionEnrollments } = await supabase
        .from('class_enrollments')
        .select('class_id, status')
        .in('class_id', classRows.map((course) => course.id))
      setEnrollments((sectionEnrollments as Enrollment[]) ?? [])
    }
    setLoading(false)
  }, [])

  useEffect(() => {
    void loadData()
  }, [loadData])

  const createCourse = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    setSaving(true)
    setError(null)
    setMessage(null)
    const supabase = createClient()
    const { error: insertError } = await supabase.from('classes').insert({
      course_code: courseForm.course_code.trim().toUpperCase(),
      course_name: courseForm.course_name.trim(),
      semester: courseForm.semester.trim(),
      capacity: Number(courseForm.capacity),
      lecturer_id: courseForm.lecturer_id || null,
    })
    if (insertError) setError(insertError.message)
    else {
      setCourseForm({ course_code: '', course_name: '', semester: '', capacity: '40', lecturer_id: '' })
      setMessage('Course offering created.')
      await loadData()
    }
    setSaving(false)
  }

  const enrollStudent = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    setSaving(true)
    setError(null)
    setMessage(null)
    const supabase = createClient()
    const { error: insertError } = await supabase.from('class_enrollments').insert({
      class_id: enrollmentForm.class_id,
      student_id: enrollmentForm.student_id,
    })
    if (insertError) setError(insertError.message)
    else {
      setMessage('Student enrolled.')
      await loadData()
    }
    setSaving(false)
  }

  const canManage = ['ADMIN', 'STAFF', 'HOD'].includes(role)
  const enrollmentCount = (classId: string) => enrollments.filter((item) => item.class_id === classId && item.status === 'ENROLLED').length
  const totalEnrolled = enrollments.filter((item) => item.status === 'ENROLLED').length
  const totalCapacity = classes.reduce((sum, course) => sum + course.capacity, 0)
  const capacityRate = totalCapacity > 0 ? (totalEnrolled / totalCapacity) * 100 : 0
  const capacityLabel = capacityRate > 0 && capacityRate < 1 ? '<1%' : `${Math.round(capacityRate)}%`
  const assignedLecturers = new Set(classes.map((course) => course.lecturer_id).filter(Boolean)).size

  const statCards = useMemo(() => {
    if (canManage) {
      return [
        { label: 'Course sections', value: String(classes.length), helper: term ? `${term.name} catalog` : 'All offerings', icon: BookOpen },
        { label: 'Enrollments', value: String(totalEnrolled), helper: 'Active student registrations', icon: Users },
        { label: 'Capacity used', value: capacityLabel, helper: `${totalCapacity} total seats`, icon: Gauge },
        { label: 'Lecturers assigned', value: String(assignedLecturers), helper: 'Teaching this catalog', icon: GraduationCap },
      ]
    }
    if (role === 'LECTURER') {
      return [
        { label: 'My sections', value: String(classes.length), helper: 'Assigned to you', icon: BookOpen },
        { label: 'Students enrolled', value: String(totalEnrolled), helper: 'Across your sections', icon: Users },
        { label: 'Capacity used', value: capacityLabel, helper: `${totalCapacity} total seats`, icon: Gauge },
        { label: 'Current term', value: term?.name ?? '—', helper: term ? `${formatDate(term.starts_on)} – ${formatDate(term.ends_on)}` : 'No active term', icon: GraduationCap },
      ]
    }
    return [
      { label: 'My courses', value: String(classes.length), helper: 'Registered this term', icon: BookOpen },
      { label: 'Enrolled sections', value: String(totalEnrolled), helper: 'Active registrations', icon: Users },
      { label: 'Capacity used', value: capacityLabel, helper: 'Across your sections', icon: Gauge },
      { label: 'Current term', value: term?.name ?? '—', helper: term ? 'Registration complete' : 'No active term', icon: GraduationCap },
    ]
  }, [assignedLecturers, canManage, capacityLabel, classes.length, role, term, totalCapacity, totalEnrolled])

  if (loading) {
    return <div className="w-full px-4 py-5 sm:px-6 sm:py-8 lg:px-8"><div className="flex items-center gap-2 py-10 text-sm text-slate-600 dark:text-slate-400"><Spinner /> Loading courses…</div></div>
  }

  return (
    <div className="w-full px-4 py-5 sm:px-6 sm:py-8 lg:px-8">
      <AcademicHeader
        title={<LocalizedText>Courses & enrollment</LocalizedText>}
        description={canManage
          ? 'Manage course offerings, teaching assignments, and student enrollment.'
          : role === 'LECTURER'
            ? 'Your assigned course sections and enrolled students for the current term.'
            : 'Your registered course sections for the current term.'}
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
              <p className="mt-3 truncate text-2xl font-semibold leading-none sm:text-[1.75rem] tracking-tight text-slate-900 dark:text-slate-100">{stat.value}</p>
              <p className="mt-1.5 text-[11px] leading-4 sm:mt-2 sm:text-xs sm:leading-5 text-slate-500 dark:text-slate-400">{stat.helper}</p>
            </Card>
          )
        })}
      </div>

      {error && <Alert variant="destructive" className="mt-5 rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800 dark:border-red-900 dark:bg-red-950/40"><AlertDescription>{error}</AlertDescription></Alert>}
      {message && <Alert variant="success" className="mt-5 rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800 dark:border-green-900 dark:bg-green-950/40"><AlertDescription>{message}</AlertDescription></Alert>}

      {canManage && (
        <div className="mt-4 sm:mt-5 grid gap-4 sm:gap-5 lg:grid-cols-2">
          <Card className="p-4 sm:p-5">
            <div className="flex items-start gap-3">
              <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-emerald-50 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
                <BookOpen className="h-[18px] w-[18px]" />
              </span>
              <div>
                <h2 className="text-[15px] font-semibold text-slate-900 dark:text-slate-100">Create course offering</h2>
                <p className="mt-0.5 text-xs text-slate-500 dark:text-slate-400">Add a section to the current academic catalog.</p>
              </div>
            </div>
            <form onSubmit={createCourse} className="mt-4 grid gap-3 sm:grid-cols-2">
              <div>
                <Label htmlFor="course-code" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Course code</Label>
                <Input id="course-code" required maxLength={24} value={courseForm.course_code} onChange={(e) => setCourseForm({ ...courseForm, course_code: e.target.value })} placeholder="e.g. SE204" />
              </div>
              <div>
                <Label htmlFor="course-name" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Course name</Label>
                <Input id="course-name" required maxLength={120} value={courseForm.course_name} onChange={(e) => setCourseForm({ ...courseForm, course_name: e.target.value })} placeholder="Software Engineering" />
              </div>
              <div>
                <Label htmlFor="course-term" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Term</Label>
                <Input id="course-term" required maxLength={40} value={courseForm.semester} onChange={(e) => setCourseForm({ ...courseForm, semester: e.target.value })} placeholder="Fall 2026" />
              </div>
              <div>
                <Label htmlFor="course-capacity" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Capacity</Label>
                <Input id="course-capacity" required type="number" min="1" max="500" value={courseForm.capacity} onChange={(e) => setCourseForm({ ...courseForm, capacity: e.target.value })} />
              </div>
              <div className="sm:col-span-2">
                <Label htmlFor="course-lecturer" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Lecturer</Label>
                <Select id="course-lecturer" value={courseForm.lecturer_id} onChange={(e) => setCourseForm({ ...courseForm, lecturer_id: e.target.value })}>
                  <option value="">Assign lecturer (optional)</option>
                  {lecturers.map((lecturer) => <option key={lecturer.id} value={lecturer.id}>{firstRelation(lecturer.user)?.full_name || 'Lecturer'}</option>)}
                </Select>
              </div>
              <Button disabled={saving} className="bg-emerald-800 text-white hover:bg-emerald-900 sm:col-span-2">{saving ? 'Saving…' : 'Create offering'}</Button>
            </form>
          </Card>

          <Card className="p-4 sm:p-5">
            <div className="flex items-start gap-3">
              <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-emerald-50 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
                <UserPlus className="h-[18px] w-[18px]" />
              </span>
              <div>
                <h2 className="text-[15px] font-semibold text-slate-900 dark:text-slate-100">Enroll a student</h2>
                <p className="mt-0.5 text-xs text-slate-500 dark:text-slate-400">Register a student into an existing course section.</p>
              </div>
            </div>
            <form onSubmit={enrollStudent} className="mt-4 space-y-3">
              <div>
                <Label htmlFor="enroll-course" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Course section</Label>
                <Select id="enroll-course" required value={enrollmentForm.class_id} onChange={(e) => setEnrollmentForm({ ...enrollmentForm, class_id: e.target.value })}>
                  <option value="">Select course</option>
                  {classes.map((course) => <option key={course.id} value={course.id}>{course.course_code} · {course.semester}</option>)}
                </Select>
              </div>
              <div>
                <Label htmlFor="enroll-student" className="mb-1.5 block text-[11px] font-medium uppercase tracking-wide text-slate-500 dark:text-slate-400">Student</Label>
                <Select id="enroll-student" required value={enrollmentForm.student_id} onChange={(e) => setEnrollmentForm({ ...enrollmentForm, student_id: e.target.value })}>
                  <option value="">Select student</option>
                  {students.map((student) => <option key={student.id} value={student.id}>{student.student_id_number || 'No ID'} · {firstRelation(student.user)?.full_name || 'Student'}</option>)}
                </Select>
              </div>
              <Button disabled={saving || !classes.length || !students.length} className="bg-emerald-800 text-white hover:bg-emerald-900">{saving ? 'Saving…' : 'Enroll student'}</Button>
            </form>
          </Card>
        </div>
      )}

      <div className="mt-4 sm:mt-6 flex items-end justify-between gap-3">
        <div>
          <h2 className="text-[15px] font-semibold text-slate-900 dark:text-slate-100">Course sections</h2>
          <p className="mt-0.5 text-xs text-slate-500 dark:text-slate-400">{classes.length} {classes.length === 1 ? 'offering' : 'offerings'} in the current view</p>
        </div>
      </div>

      {classes.length === 0 ? (
        <Card className="mt-4 p-10 text-center">
          <p className="text-sm font-medium text-slate-800 dark:text-slate-200">
            {canManage ? 'No course offerings yet' : 'No courses are assigned to your account'}
          </p>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            {canManage ? 'Create the first offering using the form above.' : 'Assigned sections will appear here once published.'}
          </p>
        </Card>
      ) : (
        <div className="mt-4 grid gap-4 md:grid-cols-2 xl:grid-cols-3">
          {classes.map((course) => {
            const lecturer = firstRelation(course.lecturer)
            const enrolled = enrollmentCount(course.id)
            const fill = course.capacity > 0 ? Math.min(100, Math.round((enrolled / course.capacity) * 100)) : 0
            const full = enrolled >= course.capacity
            return (
              <Card key={course.id} className="flex flex-col p-5">
                <div className="flex items-start justify-between gap-3">
                  <span className="rounded-md bg-emerald-50 px-2 py-1 font-mono text-[11px] font-semibold text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-300">
                    {course.course_code}
                  </span>
                  <Badge variant="secondary" className="whitespace-nowrap">{course.semester}</Badge>
                </div>
                <h3 className="mt-3 text-[15px] font-semibold leading-6 text-slate-900 dark:text-slate-100">{course.course_name}</h3>
                <div className="mt-3 flex items-center gap-2 text-xs text-slate-500 dark:text-slate-400">
                  <GraduationCap className="h-4 w-4 shrink-0 text-slate-400" aria-hidden="true" />
                  <span className="truncate">{firstRelation(lecturer?.user)?.full_name || 'Lecturer not assigned'}</span>
                </div>
                <div className="mt-4 border-t border-slate-100 pt-4 dark:border-slate-800">
                  <div className="flex items-baseline justify-between gap-3">
                    <p className="text-xs text-slate-500 dark:text-slate-400">
                      {canManage ? `${enrolled} of ${course.capacity} enrolled` : `Capacity ${course.capacity}`}
                    </p>
                    <p className={`text-[11px] font-medium ${full ? 'text-amber-700 dark:text-amber-400' : 'text-emerald-800 dark:text-emerald-300'}`}>
                      {full ? 'Full' : `${Math.max(0, course.capacity - enrolled)} seats left`}
                    </p>
                  </div>
                  <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-slate-100 dark:bg-slate-800">
                    <div className={`h-full rounded-full ${full ? 'bg-amber-500' : 'bg-emerald-700'}`} style={{ width: `${fill}%` }} />
                  </div>
                </div>
              </Card>
            )
          })}
        </div>
      )}
    </div>
  )
}
