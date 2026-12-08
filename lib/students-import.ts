export const ACADEMIC_FACULTIES = [
  {
    name: 'Engineering',
    majors: ['Software Engineering', 'AI & Machine Learning', 'Cyber Security'],
  },
  {
    name: 'Management',
    majors: ['Tourism Management', 'Business Administration', 'Management'],
  },
] as const

export const ALL_MAJORS = ACADEMIC_FACULTIES.flatMap((faculty) => faculty.majors)

export const STUDENT_BATCHES = Array.from({ length: 15 }, (_, index) => index + 1)

export const STUDENT_STATUSES = ['APPLICANT', 'ADMITTED', 'ACTIVE', 'ON_LEAVE', 'SUSPENDED', 'WITHDRAWN', 'GRADUATED']

export interface StudentImportRow {
  full_name: string
  email: string
  phone: string
  student_id_number: string
  faculty: string
  major: string
  batch: number
  year_level: string
  status: string
}

export interface StudentImportResult {
  created: number
  updated: number
  failed: number
  errors: { row: number; message: string }[]
}

export const IMPORT_TEMPLATE_HEADER =
  'full_name,email,phone,student_id_number,faculty,major,batch,year_level,status'

export const IMPORT_TEMPLATE_SAMPLE =
  'Sokha Chan,sokha.chan@kit.edu,012345678,KIT-26-0101,Engineering,Software Engineering,1,1,ACTIVE'

function splitCsvLine(line: string): string[] {
  const cells: string[] = []
  let cell = ''
  let quoted = false

  for (let index = 0; index < line.length; index += 1) {
    const char = line[index]
    if (quoted) {
      if (char === '"' && line[index + 1] === '"') {
        cell += '"'
        index += 1
      } else if (char === '"') {
        quoted = false
      } else {
        cell += char
      }
    } else if (char === '"') {
      quoted = true
    } else if (char === ',') {
      cells.push(cell.trim())
      cell = ''
    } else {
      cell += char
    }
  }

  cells.push(cell.trim())
  return cells
}

function normalizeHeader(header: string) {
  return header.toLowerCase().replace(/[^a-z0-9]/g, '')
}

const HEADER_ALIASES: Record<string, keyof StudentImportRow> = {
  name: 'full_name',
  fullname: 'full_name',
  studentname: 'full_name',
  email: 'email',
  emailaddress: 'email',
  phone: 'phone',
  phonenumber: 'phone',
  mobile: 'phone',
  studentid: 'student_id_number',
  studentidnumber: 'student_id_number',
  idnumber: 'student_id_number',
  faculty: 'faculty',
  department: 'faculty',
  major: 'major',
  program: 'major',
  batch: 'batch',
  batchnumber: 'batch',
  cohort: 'batch',
  year: 'year_level',
  yearlevel: 'year_level',
  level: 'year_level',
  status: 'status',
}

export function facultyForMajor(major: string | null | undefined) {
  if (!major) return ''
  const match = ACADEMIC_FACULTIES.find((faculty) =>
    (faculty.majors as readonly string[]).some((item) => item.toLowerCase() === major.toLowerCase()),
  )
  return match?.name ?? ''
}

export function parseStudentCsv(text: string): { rows: StudentImportRow[]; errors: string[] } {
  const errors: string[] = []
  const lines = text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => line.length > 0)

  if (lines.length < 2) {
    return { rows: [], errors: ['Paste a CSV with a header row and at least one student.'] }
  }

  const headers = splitCsvLine(lines[0]).map(normalizeHeader)
  const columns = new Map<number, keyof StudentImportRow>()
  headers.forEach((header, index) => {
    const field = HEADER_ALIASES[header]
    if (field) columns.set(index, field)
  })

  const required: (keyof StudentImportRow)[] = ['full_name', 'email', 'batch']
  const missing = required.filter((field) => ![...columns.values()].includes(field))
  if (missing.length > 0) {
    return {
      rows: [],
      errors: [`Missing required column${missing.length > 1 ? 's' : ''}: ${missing.join(', ')}.`],
    }
  }

  const rows: StudentImportRow[] = []

  lines.slice(1).forEach((line, lineIndex) => {
    const sourceRow = lineIndex + 2
    const cells = splitCsvLine(line)
    const record: StudentImportRow = {
      full_name: '',
      email: '',
      phone: '',
      student_id_number: '',
      faculty: '',
      major: '',
      batch: 0,
      year_level: '',
      status: 'ACTIVE',
    }

    columns.forEach((field, index) => {
      const value = cells[index] ?? ''
      if (field === 'batch') return
      if (field === 'full_name' || field === 'email' || field === 'phone' || field === 'student_id_number' ||
        field === 'faculty' || field === 'major' || field === 'year_level' || field === 'status') {
        record[field] = value
      }
    })

    const batchColumn = [...columns.entries()].find(([, field]) => field === 'batch')?.[0]
    const batchValue = batchColumn !== undefined ? cells[batchColumn] ?? '' : ''
    const batch = Number(batchValue.match(/\d+/)?.[0] ?? '')

    const rowErrors: string[] = []
    if (!record.full_name) rowErrors.push('full name is required')
    if (!record.email) rowErrors.push('email is required')
    if (!Number.isInteger(batch) || batch < 1 || batch > 15) rowErrors.push('batch must be between 1 and 15')

    if (record.major && !ALL_MAJORS.some((major) => major.toLowerCase() === record.major.toLowerCase())) {
      rowErrors.push(`major "${record.major}" is not offered`)
    }
    if (record.major) {
      record.major = ALL_MAJORS.find((major) => major.toLowerCase() === record.major.toLowerCase()) ?? record.major
    }
    if (!record.faculty && record.major) {
      record.faculty = facultyForMajor(record.major)
    }
    if (record.faculty) {
      const knownFaculty = ACADEMIC_FACULTIES.find((faculty) =>
        faculty.name.toLowerCase() === record.faculty.toLowerCase(),
      )
      if (!knownFaculty) {
        rowErrors.push(`faculty "${record.faculty}" is not recognised`)
      } else {
        record.faculty = knownFaculty.name
        if (record.major && !(knownFaculty.majors as readonly string[]).includes(record.major)) {
          rowErrors.push(`${record.major} is not part of ${knownFaculty.name}`)
        }
      }
    }

    if (record.year_level && (!/^\d+$/.test(record.year_level) || Number(record.year_level) < 1 || Number(record.year_level) > 8)) {
      rowErrors.push('year level must be between 1 and 8')
    }
    record.status = record.status.toUpperCase()
    if (!STUDENT_STATUSES.includes(record.status)) rowErrors.push(`status "${record.status}" is not valid`)

    if (rowErrors.length > 0) {
      errors.push(`Row ${sourceRow}: ${rowErrors.join('; ')}.`)
      return
    }

    rows.push({ ...record, batch })
  })

  return { rows, errors }
}
