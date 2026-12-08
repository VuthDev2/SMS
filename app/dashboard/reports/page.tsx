'use client'

import { useEffect, useMemo, useState } from 'react'
import { PageHeader } from '@/components/ui/page-header'
import { Download, FileSpreadsheet, Printer } from 'lucide-react'
import Link from 'next/link'
import { createClient } from '@/lib/supabase/client'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { LocalizedText } from '@/components/providers/app-preferences'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { Label } from '@/components/ui/label'

interface ReportRow {
  id: string
  percentage: number
  status: string
  total_classes: number
  attended: number
  absent: number
  late: number
  classes?: { course_code?: string; course_name?: string } | null
  students?: { student_id_number?: string; users?: { full_name?: string } | null } | null
}

export default function ReportsPage() {
  const [reports, setReports] = useState<ReportRow[]>([])
  const [loading, setLoading] = useState(true)
  const [semester, setSemester] = useState('Current Semester')
  const [format, setFormat] = useState('CSV')
  const [threshold, setThreshold] = useState(75)

  useEffect(() => {
    const loadReports = async () => {
      const supabase = createClient()
      const { data } = await supabase
        .from('attendance_reports')
        .select('id, student_id, class_id, percentage, status, total_classes, attended, absent, late')
        .order('percentage', { ascending: true })

      const studentIds = Array.from(new Set((data ?? []).map((r: any) => r.student_id).filter(Boolean)))
      const classIds = Array.from(new Set((data ?? []).map((r: any) => r.class_id).filter(Boolean)))
      const [{ data: studentRows }, { data: classRows }] = await Promise.all([
        studentIds.length ? supabase.from('students').select('id, student_id_number, user:users(full_name)').in('id', studentIds) : Promise.resolve({ data: [] }),
        classIds.length ? supabase.from('classes').select('id, course_code, course_name').in('id', classIds) : Promise.resolve({ data: [] }),
      ])
      const studentMap = new Map((studentRows ?? []).map((s: any) => [s.id, s]))
      const classMap = new Map((classRows ?? []).map((c: any) => [c.id, c]))
      const mapped = (data ?? []).map((r: any) => {
        const student = studentMap.get(r.student_id)
        const cls = classMap.get(r.class_id)
        return {
          ...r,
          classes: cls ? { course_code: cls.course_code, course_name: cls.course_name } : null,
          students: student ? { student_id_number: student.student_id_number, users: { full_name: student.user?.full_name ?? student.users?.full_name } } : null,
        }
      })
      setReports((mapped as ReportRow[]) ?? [])
      setLoading(false)
    }
    void loadReports()
  }, [])

  const filtered = reports

  const exportCsv = () => {
    const rows = [
      ['Student', 'Student ID', 'Course Code', 'Course Name', 'Attendance %', 'Status', 'Total', 'Present', 'Absent', 'Late'],
      ...filtered.map((report) => [
        report.students?.users?.full_name ?? '',
        report.students?.student_id_number ?? '',
        report.classes?.course_code ?? '',
        report.classes?.course_name ?? '',
        String(Number(report.percentage || 0).toFixed(1)),
        report.status ?? '',
        String(report.total_classes ?? 0),
        String(report.attended ?? 0),
        String(report.absent ?? 0),
        String(report.late ?? 0),
      ]),
    ]
    const csv = rows.map((row) => row.map((value) => `"${String(value).replaceAll('"', '""')}"`).join(',')).join('\n')
    const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv;charset=utf-8;' }))
    const anchor = document.createElement('a')
    anchor.href = url
    anchor.download = `salms-report-${threshold}.csv`
    anchor.click()
    URL.revokeObjectURL(url)
  }

  const handleExport = () => {
    if (format === 'PDF') {
      window.print()
    } else {
      exportCsv()
    }
  }

  const reportOptions = [
    { title: 'Attendance Summary', description: 'Class-level percentages, total sessions, present, absent, and late counts.', href: '/dashboard/analytics' },
    { title: 'At-Risk Students', description: 'Students below the threshold for intervention planning.', href: '/dashboard/at-risk' },
    { title: 'Leave Workflow', description: 'Pending, approved, and rejected leave requests with reviewer decisions.', href: '/dashboard/leave-reviews' },
  ]

  return (
    <div className="w-full px-4 py-5 sm:px-6 lg:px-8">
      <div className="mb-5 flex flex-col gap-3 sm:mb-8 sm:gap-4 sm:flex-row sm:items-center sm:justify-between">
        <PageHeader title={<LocalizedText>Reports</LocalizedText>} description="Export attendance, leave, and risk reports for department review." />
        <Button onClick={() => window.print()} className="bg-gray-900 hover:bg-gray-800 text-white">
          <Printer className="h-4 w-4 mr-2" />
          Print
        </Button>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-4 sm:gap-6">
        {reportOptions.map((report) => (
          <Card key={report.title} className="p-4 sm:p-6 border border-gray-200 rounded-lg">
            <FileSpreadsheet className="h-8 w-8 text-green-700 mb-4" />
            <h2 className="text-lg font-semibold text-gray-900">{report.title}</h2>
            <p className="text-sm text-gray-600 mt-2 min-h-16">{report.description}</p>
            <Button className="mt-4 sm:mt-6 w-full bg-green-700 hover:bg-green-700 text-white" asChild>
              <Link href={report.href}>
                <Download className="h-4 w-4 mr-2" />
                Open Export
              </Link>
            </Button>
          </Card>
        ))}
      </div>

      <Card className="mt-4 sm:mt-8 p-6 border border-gray-200 rounded-lg">
        <h2 className="text-lg font-semibold text-gray-900 mb-3">Report Controls</h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <Label className="text-sm font-medium text-gray-700">
            Semester
            <Select value={semester} onChange={(e) => setSemester(e.target.value)} className="mt-2 w-full rounded-lg border border-gray-300 px-3 py-2">
              <option>Current Semester</option>
              <option>Previous Semester</option>
            </Select>
          </Label>
          <Label className="text-sm font-medium text-gray-700">
            Format
            <Select value={format} onChange={(e) => setFormat(e.target.value)} className="mt-2 w-full rounded-lg border border-gray-300 px-3 py-2">
              <option>CSV</option>
              <option>PDF</option>
            </Select>
          </Label>
          <Label className="text-sm font-medium text-gray-700">
            At-risk threshold
            <Input value={threshold} onChange={(e) => setThreshold(Number(e.target.value))} className="mt-2 w-full rounded-lg border border-gray-300 px-3 py-2" type="number" min={0} max={100} />
          </Label>
        </div>
        <div className="mt-4 flex items-center justify-between">
          <p className="text-sm text-gray-600">{loading ? 'Loading reports…' : `${filtered.length} records ready for export.`}</p>
          <Button onClick={handleExport} className="bg-green-700 hover:bg-green-700 text-white">
            <Download className="h-4 w-4 mr-2" />
            Export {format}
          </Button>
        </div>
      </Card>
    </div>
  )
}
