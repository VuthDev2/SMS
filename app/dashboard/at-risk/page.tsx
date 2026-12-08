'use client'

import { useEffect, useState } from 'react'
import { PageHeader } from '@/components/ui/page-header'
import { Download, Search } from 'lucide-react'
import { createClient } from '@/lib/supabase/client'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { LocalizedText } from '@/components/providers/app-preferences'
import { Input } from '@/components/ui/input'
import { Table, TableHeader, TableBody, TableRow, TableHead, TableCell } from '@/components/ui/table'
import { Badge } from '@/components/ui/badge'
import { Label } from '@/components/ui/label'

interface AtRiskRecord {
  id: string
  studentName: string
  studentNumber: string
  courseCode: string
  courseName: string
  percentage: number
  status: string
  absent: number
  late: number
}

export default function AtRiskPage() {
  const [records, setRecords] = useState<AtRiskRecord[]>([])
  const [filter, setFilter] = useState('')
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const loadRecords = async () => {
      const supabase = createClient()
      const { data } = await supabase
        .from('attendance_reports')
        .select(`
          id,
          student_id,
          class_id,
          percentage,
          status,
          absent,
          late
        `)
        .in('status', ['AT_RISK', 'CRITICAL'])
        .order('percentage', { ascending: true })

      const studentIds = Array.from(new Set((data ?? []).map((r: any) => r.student_id).filter(Boolean)))
      const classIds = Array.from(new Set((data ?? []).map((r: any) => r.class_id).filter(Boolean)))
      const [{ data: studentRows }, { data: classRows }] = await Promise.all([
        studentIds.length ? supabase.from('students').select('id, student_id_number, user:users(full_name)').in('id', studentIds) : Promise.resolve({ data: [] }),
        classIds.length ? supabase.from('classes').select('id, course_code, course_name').in('id', classIds) : Promise.resolve({ data: [] }),
      ])
      const studentMap = new Map((studentRows ?? []).map((s: any) => [s.id, s]))
      const classMap = new Map((classRows ?? []).map((c: any) => [c.id, c]))

      const formatted = (data ?? []).map((record: any) => {
        const student = studentMap.get(record.student_id)
        const cls = classMap.get(record.class_id)
        return {
          id: record.id,
          studentName: student?.user?.full_name ?? student?.users?.full_name ?? 'Unknown Student',
          studentNumber: student?.student_id_number ?? 'N/A',
          courseCode: cls?.course_code ?? 'N/A',
          courseName: cls?.course_name ?? 'Unknown Class',
          percentage: Number(record.percentage ?? 0),
          status: record.status ?? 'AT_RISK',
          absent: Number(record.absent ?? 0),
          late: Number(record.late ?? 0),
        }
      })

      setRecords(formatted)
      setLoading(false)
    }

    loadRecords()
  }, [])

  const filteredRecords = records.filter((record) => {
    const haystack = `${record.studentName} ${record.studentNumber} ${record.courseCode} ${record.courseName}`.toLowerCase()
    return haystack.includes(filter.toLowerCase())
  })

  const downloadCsv = () => {
    const rows = [
      ['Student', 'Student ID', 'Course', 'Course Name', 'Attendance', 'Status', 'Absent', 'Late'],
      ...filteredRecords.map((record) => [
        record.studentName,
        record.studentNumber,
        record.courseCode,
        record.courseName,
        `${record.percentage.toFixed(1)}%`,
        record.status,
        String(record.absent),
        String(record.late),
      ]),
    ]
    const csv = rows.map((row) => row.map((value) => `"${value.replaceAll('"', '""')}"`).join(',')).join('\n')
    const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv;charset=utf-8;' }))
    const anchor = document.createElement('a')
    anchor.href = url
    anchor.download = 'salms-at-risk-students.csv'
    anchor.click()
    URL.revokeObjectURL(url)
  }

  if (loading) {
    return (
      <div className="w-full px-4 py-5 sm:px-6 lg:px-8">
        <div className="space-y-4">
          {[1, 2, 3].map((item) => (
            <div key={item} className="h-20 rounded-lg bg-gray-200 animate-pulse" />
          ))}
        </div>
      </div>
    )
  }

  return (
    <div className="w-full px-4 py-5 sm:px-6 lg:px-8">
      <div className="mb-5 flex flex-col gap-3 sm:mb-8 sm:gap-4 sm:flex-row sm:items-center sm:justify-between">
        <PageHeader title={<LocalizedText>At-Risk Students</LocalizedText>} description="Students below the 75% minimum attendance threshold." />
        <Button onClick={downloadCsv} className="bg-green-700 hover:bg-green-700 text-white">
          <Download className="h-4 w-4 mr-2" />
          Export CSV
        </Button>
      </div>

      <Card className="p-4 border border-gray-200 rounded-lg mb-6">
        <Label className="flex items-center gap-3">
          <Search className="h-5 w-5 text-gray-400" />
          <Input
            value={filter}
            onChange={(event) => setFilter(event.target.value)}
            className="w-full outline-none text-sm"
            placeholder="Filter by student, ID, or class"
          />
        </Label>
      </Card>

      <Card className="border border-gray-200 rounded-lg overflow-hidden">
        <div className="overflow-x-auto">
          <Table className="w-full">
            <TableHeader className="bg-gray-50 border-b border-gray-200">
              <TableRow>
                <TableHead className="px-5 py-3 text-left text-sm font-semibold text-gray-900">Student</TableHead>
                <TableHead className="px-5 py-3 text-left text-sm font-semibold text-gray-900">Class</TableHead>
                <TableHead className="px-5 py-3 text-left text-sm font-semibold text-gray-900">Attendance</TableHead>
                <TableHead className="px-5 py-3 text-left text-sm font-semibold text-gray-900">Absences</TableHead>
                <TableHead className="px-5 py-3 text-left text-sm font-semibold text-gray-900">Priority</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {filteredRecords.map((record) => (
                <TableRow key={record.id} className="border-b border-gray-100">
                  <TableCell className="px-5 py-4">
                    <p className="font-medium text-gray-900">{record.studentName}</p>
                    <p className="text-xs text-gray-500">{record.studentNumber}</p>
                  </TableCell>
                  <TableCell className="px-5 py-4">
                    <p className="font-medium text-gray-900">{record.courseCode}</p>
                    <p className="text-xs text-gray-500">{record.courseName}</p>
                  </TableCell>
                  <TableCell className="px-5 py-4 font-semibold text-red-700">{record.percentage.toFixed(1)}%</TableCell>
                  <TableCell className="px-5 py-4 text-sm text-gray-700">{record.absent} absent, {record.late} late</TableCell>
                  <TableCell className="px-5 py-4">
                    <Badge variant={record.percentage < 60 ? 'destructive' : 'warning'}>
                      {record.percentage < 60 ? 'Critical' : 'At Risk'}
                    </Badge>
                  </TableCell>
                </TableRow>
              ))}
              {filteredRecords.length === 0 && (
                <TableRow>
                  <TableCell className="px-5 py-10 text-center text-gray-500" colSpan={5}>No at-risk students found.</TableCell>
                </TableRow>
              )}
            </TableBody>
          </Table>
        </div>
      </Card>
    </div>
  )
}
