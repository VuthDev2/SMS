'use client'

import {
  Children,
  cloneElement,
  createContext,
  isValidElement,
  type ReactNode,
  useContext,
  useEffect,
  useState,
  useId,
} from 'react'
import { Moon, Sun } from 'lucide-react'

type Theme = 'light' | 'dark'
type Language = 'en' | 'km'

interface AppPreferences {
  theme: Theme
  language: Language
  toggleTheme: () => void
  setLanguage: (language: Language) => void
  translate: (text: string) => string
}

const translations: Record<string, string> = {
  Dashboard: 'ផ្ទាំងគ្រប់គ្រង',
  'My Profile': 'ប្រវត្តិរូបរបស់ខ្ញុំ',
  Notifications: 'ការជូនដំណឹង',
  Requests: 'សំណើ',
  Announcements: 'សេចក្តីជូនដំណឹង',
  'My Courses': 'វគ្គសិក្សារបស់ខ្ញុំ',
  Timetable: 'កាលវិភាគ',
  Attendance: 'វត្តមាន',
  Grades: 'ពិន្ទុ',
  'Internship results': 'លទ្ធផលកម្មសិក្សា',
  'Internship Results': 'លទ្ធផលកម្មសិក្សា',
  'Internship evaluations': 'ការវាយតម្លៃកម្មសិក្សា',
  'Degree Progress': 'វឌ្ឍនភាពសញ្ញាបត្រ',
  Registration: 'ការចុះឈ្មោះ',
  Fees: 'ថ្លៃសិក្សា',
  'Leave Requests': 'សំណើសុំច្បាប់',
  'Grade Entry': 'បញ្ចូលពិន្ទុ',
  'Grade entry': 'បញ្ចូលពិន្ទុ',
  'Mark Attendance': 'កត់ត្រាវត្តមាន',
  'Leave Reviews': 'ពិនិត្យសំណើសុំច្បាប់',
  Admissions: 'ការចូលរៀន',
  Students: 'និស្សិត',
  'Courses & Enrollment': 'វគ្គសិក្សា និងការចុះឈ្មោះ',
  'Fees & Payments': 'ថ្លៃសិក្សា និងការទូទាត់',
  Documents: 'ឯកសារ',
  Transcripts: 'ប្រតិចារឹក',
  Workflow: 'ដំណើរការការងារ',
  'All Leave Requests': 'សំណើសុំច្បាប់ទាំងអស់',
  Analytics: 'ការវិភាគ',
  'At-Risk Students': 'និស្សិតប្រឈមហានិភ័យ',
  Reports: 'របាយការណ៍',
  Staff: 'បុគ្គលិក',
  'Staff Management': 'គ្រប់គ្រងបុគ្គលិក',
  Settings: 'ការកំណត់',
  'Audit Log': 'កំណត់ហេតុសវនកម្ម',
  'Academic Setup': 'ការរៀបចំការសិក្សា',
  Registrar: 'និយ័តករ',
  'Courses & enrollment': 'វគ្គសិក្សា និងការចុះឈ្មោះ',
  'My Attendance': 'វត្តមានរបស់ខ្ញុំ',
  'My grades': 'ពិន្ទុរបស់ខ្ញុំ',
  'Department Analytics': 'ការវិភាគផ្នែក',
  'Requests & Forms': 'សំណើ និងទម្រង់',
  'My Classes': 'ថ្នាក់របស់ខ្ញុំ',
  'Fees & payments': 'ថ្លៃសិក្សា និងការទូទាត់',
  'Create fee invoice': 'បង្កើតវិក្កយបត្រថ្លៃសិក្សា',
  'Student records': 'កំណត់ត្រានិស្សិត',
  'Course Registration': 'ការចុះឈ្មោះវគ្គសិក្សា',
  'Transcripts & Certificates': 'ប្រតិចារឹក និងវិញ្ញាបនបត្រ',
  'System Settings': 'ការកំណត់ប្រព័ន្ធ',
  'Document Management': 'ការគ្រប់គ្រងឯកសារ',
  'Leave Requests Review': 'ពិនិត្យសំណើសុំច្បាប់',
  'Leave Workflow': 'លំហូរការងារសុំច្បាប់',
  'Grade Appeals': 'ការប្តឹងឧទ្ធរណ៍ពិន្ទុ',
  'Create course offering': 'បង្កើតវគ្គសិក្សា',
  'Enroll a student': 'ចុះឈ្មោះនិស្សិត',
  'What-if GPA calculator': 'គណនាពិន្ទុ GPA សាកល្បង',
  'Report Controls': 'ការគ្រប់គ្រងរបាយការណ៍',
  'Average Attendance': 'វត្តមានមធ្យម',
  'Pending Leaves': 'សំណើសុំច្បាប់កំពុងរង់ចាំ',
  'Leave Approval Rate': 'អត្រាអនុម័តសំណើសុំច្បាប់',
  'Attendance by Class': 'វត្តមានតាមថ្នាក់',
  'Attendance Status Distribution': 'ការបែងចែកស្ថានភាពវត្តមាន',
  'Leave Status Trends': 'និន្នាការស្ថានភាពសំណើសុំច្បាប់',
  'Class Enrollment Overview': 'ទិដ្ឋភាពទូទៅនៃការចុះឈ្មោះថ្នាក់',
  'Average Attendance by Class': 'វត្តមានមធ្យមតាមថ្នាក់',
  'New request': 'សំណើថ្មី',
  'Submit request': 'ដាក់ស្នើសំណើ',
  'Submit appeal': 'ដាក់ស្នើការប្តឹងឧទ្ធរណ៍',
  'Create invoice': 'បង្កើតវិក្កយបត្រ',
  'Record payment': 'កត់ត្រាការទូទាត់',
  'Enroll student': 'ចុះឈ្មោះនិស្សិត',
  'Create offering': 'បង្កើតវគ្គសិក្សា',
  'Issue transcript': 'ចេញប្រតិចារឹក',
  'Save grade': 'រក្សាទុកពិន្ទុ',
  'Saving…': 'កំពុងរក្សាទុក…',
  'Save changes': 'រក្សាទុកការផ្លាស់ប្តូរ',
  'Save Settings': 'រក្សាទុកការកំណត់',
  'Create period': 'បង្កើតរយៈពេល',
  'Add requirement': 'បន្ថែមតម្រូវការ',
  'Add class schedule': 'បន្ថែមកាលវិភាគថ្នាក់',
  'Edit class schedule': 'កែសម្រួលកាលវិភាគថ្នាក់',
  'Select a class': 'ជ្រើសរើសថ្នាក់',
  'Period name': 'ឈ្មោះរយៈពេល',
  'Starts': 'ចាប់ផ្តើម',
  'Ends': 'បញ្ចប់',
  'Course code': 'លេខកូដវគ្គសិក្សា',
  'Course name': 'ឈ្មោះវគ្គសិក្សា',
  'Required course': 'វគ្គសិក្សាតម្រូវ',
  'Registration periods': 'រយៈពេលចុះឈ្មោះ',
  'Degree requirements': 'តម្រូវការសញ្ញាបត្រ',
  'Activate': 'ធ្វើឱ្យសកម្ម',
  'Deactivate': 'បិទដំណើរការ',
  'Edit': 'កែសម្រួល',
  'Cancel': 'បោះបង់',
  'Export CSV': 'នាំចេញ CSV',
  'Sign out': 'ចាកចេញ',
  'Open menu': 'បើកម៉ឺនុយ',
  'Close menu': 'បិទម៉ឺនុយ',
  'Switch to dark mode': 'ប្តូរទៅរបៀបងងឹត',
  'Switch to light mode': 'ប្តូរទៅរបៀបភ្លឺ',
  'Change language': 'ប្តូរភាសា',
  'Select student': 'ជ្រើសរើសនិស្សិត',
  'Fee description': 'ការពិពណ៌នាថ្លៃសិក្សា',
  'Payment amount': 'ចំនួនទឹកប្រាក់ទូទាត់',
  'No fee invoices found.': 'រកមិនឃើញវិក្កយបត្រថ្លៃសិក្សាទេ។',
  'No notifications yet.': 'មិនទាន់មានការជូនដំណឹងទេ។',
  'No requests found.': 'រកមិនឃើញសំណើទេ។',
  'No scheduled classes yet.': 'មិនទាន់មានកាលវិភាគថ្នាក់ទេ។',
  'Sign in': 'ចូលប្រើ',
  'Sign In': 'ចូលប្រើ',
  'Sign Up': 'ចុះឈ្មោះ',
  'Creating Account...': 'កំពុងបង្កើតគណនី...',
  'Full Name': 'ឈ្មោះពេញ',
  'Confirm Password': 'បញ្ជាក់ពាក្យសម្ងាត់',
  'Email Address': 'អាសយដ្ឋានអ៊ីមែល',
  Password: 'ពាក្យសម្ងាត់',
  'Create Your Account': 'បង្កើតគណនីរបស់អ្នក',
  'Student Attendance & Leave Management': 'ប្រព័ន្ធគ្រប់គ្រងវត្តមាន និងការសុំច្បាប់និស្សិត',
  'Student application': 'ពាក្យស្នើសុំចូលរៀន',
  'Application received': 'បានទទួលពាក្យស្នើសុំ',
  'Transcript Verification': 'ការផ្ទៀងផ្ទាត់ប្រតិចារឹក',
  'Request Leave': 'ស្នើសុំច្បាប់',
  'Welcome back, Rajesh': 'សូមស្វាគមន៍ការត្រឡប់មកវិញ Rajesh',
  'Welcome,': 'សូមស្វាគមន៍,',
  'Outstanding balance': 'សមតុល្យនៅសល់',
  'Recorded payments': 'ការទូទាត់ដែលបានកត់ត្រា',
  'No due date': 'គ្មានកាលបរិច្ឆេទកំណត់',
  'Paid in full': 'បានទូទាត់ពេញលេញ',
  'My fees': 'ថ្លៃសិក្សារបស់ខ្ញុំ',
  'Light': 'ភ្លឺ',
  'Dark': 'ងងឹត',
}

const PreferencesContext = createContext<AppPreferences | null>(null)

function localizeNode(node: ReactNode, language: Language): ReactNode {
  if (language === 'en') return node
  if (typeof node === 'string') return translations[node.trim()] ?? node
  if (Array.isArray(node)) return node.map((child) => localizeNode(child, language))
  if (!isValidElement<{ children?: ReactNode; [key: string]: unknown }>(node)) return node
  if (node.props.children === undefined) return node
  return cloneElement(node, {}, localizeNode(node.props.children, language))
}

export function useAppPreferences() {
  const preferences = useContext(PreferencesContext)
  if (!preferences) throw new Error('useAppPreferences must be used within AppPreferencesProvider.')
  return preferences
}

export function AppPreferencesProvider({ children }: { children: ReactNode }) {
  const [theme, setTheme] = useState<Theme>('light')
  const [language, setLanguage] = useState<Language>('en')
  const [ready, setReady] = useState(false)
  const [themeOverridden, setThemeOverridden] = useState(false)

  useEffect(() => {
    const storedTheme = localStorage.getItem('kit-theme')
    const storedLanguage = localStorage.getItem('kit-language')
    const storedOverride = localStorage.getItem('kit-theme-override')
    if (storedTheme === 'light' || storedTheme === 'dark') {
      setTheme(storedTheme)
      setThemeOverridden(storedOverride === 'true')
    } else {
      const systemDark = window.matchMedia('(prefers-color-scheme: dark)').matches
      setTheme(systemDark ? 'dark' : 'light')
      setThemeOverridden(false)
    }
    if (storedLanguage === 'en' || storedLanguage === 'km') setLanguage(storedLanguage)
    setReady(true)
  }, [])

  useEffect(() => {
    if (themeOverridden) return
    const media = window.matchMedia('(prefers-color-scheme: dark)')
    const handleChange = (event: MediaQueryListEvent) => {
      setTheme(event.matches ? 'dark' : 'light')
    }
    media.addEventListener('change', handleChange)
    return () => media.removeEventListener('change', handleChange)
  }, [themeOverridden])

  useEffect(() => {
    if (!ready) return
    document.documentElement.classList.toggle('dark', theme === 'dark')
    document.documentElement.style.colorScheme = theme
    localStorage.setItem('kit-theme', theme)
    localStorage.setItem('kit-theme-override', String(themeOverridden))
  }, [ready, theme, themeOverridden])

  useEffect(() => {
    if (!ready) return
    document.documentElement.lang = language
    localStorage.setItem('kit-language', language)
  }, [language, ready])

  const value: AppPreferences = {
    theme,
    language,
    toggleTheme: () => {
      setThemeOverridden(true)
      setTheme((current) => (current === 'dark' ? 'light' : 'dark'))
    },
    setLanguage,
    translate: (text) => language === 'km' ? translations[text] ?? text : text,
  }

  return (
    <PreferencesContext.Provider value={value}>
      {children}
    </PreferencesContext.Provider>
  )
}

export function LocalizedText({ children }: { children: string }) {
  const { translate } = useAppPreferences()
  return <>{translate(children)}</>
}

export function AppPreferenceControls({
  className = '',
  variant = 'default',
}: {
  className?: string
  variant?: 'default' | 'seamless'
}) {
  const { theme, language, toggleTheme, setLanguage, translate } = useAppPreferences()
  const languageId = useId()
  const seamless = variant === 'seamless'
  return (
    <div className={`flex items-center ${seamless ? 'gap-0.5' : 'gap-2'} ${className}`}>
      <button
        type="button"
        onClick={toggleTheme}
        aria-label={translate(theme === 'dark' ? 'Switch to light mode' : 'Switch to dark mode')}
        aria-pressed={theme === 'dark'}
        className={
          seamless
            ? 'inline-flex h-8 w-8 items-center justify-center rounded-full text-slate-600 transition-colors hover:bg-emerald-50 hover:text-emerald-800 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-green-700 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white'
            : 'inline-flex h-9 items-center gap-2 rounded-lg border border-gray-300 bg-white px-3 text-sm font-medium text-gray-700 hover:bg-gray-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-green-700 dark:border-gray-600 dark:bg-slate-900 dark:text-gray-100 dark:hover:bg-slate-800'
        }
      >
        {theme === 'dark' ? <Sun aria-hidden="true" className="h-4 w-4" /> : <Moon aria-hidden="true" className="h-4 w-4" />}
        {!seamless && <span>{translate(theme === 'dark' ? 'Light' : 'Dark')}</span>}
      </button>
      <label className="sr-only" htmlFor={languageId}>{translate('Change language')}</label>
      <select
        id={languageId}
        aria-label={translate('Change language')}
        value={language}
        onChange={(event) => setLanguage(event.target.value as Language)}
        className={
          seamless
            ? 'h-8 min-w-[4.5rem] rounded-full bg-transparent pl-2 pr-1 text-sm font-medium text-slate-600 transition-colors hover:text-emerald-800 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-green-700 dark:text-slate-300 dark:hover:text-white'
            : 'h-9 min-w-20 rounded-lg border border-gray-300 bg-white px-2 text-sm text-gray-700 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-green-700 dark:border-gray-600 dark:bg-slate-900 dark:text-gray-100'
        }
      >
        <option value="en">English</option>
        <option value="km">ខ្មែរ</option>
      </select>
    </div>
  )
}

export function localizeButtonChildren(children: ReactNode, language: Language) {
  return Children.map(children, (child) => localizeNode(child, language))
}
