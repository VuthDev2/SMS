"use client"

import { Bar, BarChart, CartesianGrid, Cell, Legend, Line, LineChart, Pie, PieChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts"

interface ClassDatum { className: string; attendance: number }
interface StatusDatum { name: string; value: number; color: string }
interface LeaveDatum { month: string; approved: number; rejected: number; pending: number }

export function AttendanceByClassChart({ data }: { data: ClassDatum[] }) {
  return (
    <ResponsiveContainer width="100%" height={320}>
      <BarChart data={data}>
        <CartesianGrid strokeDasharray="3 3" />
        <XAxis dataKey="className" />
        <YAxis domain={[0, 100]} />
        <Tooltip />
        <Legend />
        <Bar dataKey="attendance" fill="#2563eb" name="Attendance %" />
      </BarChart>
    </ResponsiveContainer>
  )
}

export function AttendanceStatusChart({ data }: { data: StatusDatum[] }) {
  return (
    <ResponsiveContainer width="100%" height={320}>
      <PieChart>
        <Pie data={data} dataKey="value" nameKey="name" outerRadius={110} label>
          {data.map((entry, index) => (
            <Cell key={`cell-${index}`} fill={entry.color} />
          ))}
        </Pie>
        <Tooltip />
        <Legend />
      </PieChart>
    </ResponsiveContainer>
  )
}

export function LeaveTrendChart({ data }: { data: LeaveDatum[] }) {
  return (
    <ResponsiveContainer width="100%" height={320}>
      <LineChart data={data}>
        <CartesianGrid strokeDasharray="3 3" />
        <XAxis dataKey="month" />
        <YAxis allowDecimals={false} />
        <Tooltip />
        <Legend />
        <Line type="monotone" dataKey="approved" stroke="#16a34a" strokeWidth={2} />
        <Line type="monotone" dataKey="rejected" stroke="#dc2626" strokeWidth={2} />
        <Line type="monotone" dataKey="pending" stroke="#d97706" strokeWidth={2} />
      </LineChart>
    </ResponsiveContainer>
  )
}
