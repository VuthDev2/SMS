'use client'

import Link from 'next/link'
import { PageHeader } from '@/components/ui/page-header'
import { CheckCircle2, Clock, FileCheck2 } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { LocalizedText } from '@/components/providers/app-preferences'

const steps = [
  { title: 'Submission', description: 'Student submits leave details and required documents.', icon: FileCheck2 },
  { title: 'Staff Review', description: 'Staff verifies dates, reason, and medical certificates.', icon: Clock },
  { title: 'Decision', description: 'Approved requests excuse absences and rejected requests store comments.', icon: CheckCircle2 },
]

export default function WorkflowPage() {
  return (
    <div className="w-full px-4 py-5 sm:px-6 lg:px-8">
      <PageHeader title={<LocalizedText>Leave Workflow</LocalizedText>} description="Process student leave requests from submission through final decision." />

      <div className="grid grid-cols-2 gap-3 mb-4 sm:gap-6 sm:mb-8 md:grid-cols-3">
        {steps.map((step) => (
          <Card key={step.title} className="p-4 sm:p-6 border border-gray-200 rounded-lg">
            <step.icon className="h-8 w-8 text-green-700 mb-4" />
            <h2 className="text-lg font-semibold text-gray-900">{step.title}</h2>
            <p className="text-sm text-gray-600 mt-2">{step.description}</p>
          </Card>
        ))}
      </div>

      <Card className="p-4 sm:p-6 border border-gray-200 rounded-lg">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="text-lg font-semibold text-gray-900">Pending Queue</h2>
            <p className="text-sm text-gray-600 mt-1">Open the review queue to approve or reject requests with staff comments.</p>
          </div>
          <Button className="bg-green-700 hover:bg-green-700 text-white" asChild>
            <Link href="/dashboard/leave-reviews">Review Requests</Link>
          </Button>
        </div>
      </Card>
    </div>
  )
}
