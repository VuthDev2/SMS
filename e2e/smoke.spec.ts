import AxeBuilder from '@axe-core/playwright'
import { expect, test } from '@playwright/test'

const studentEmail = process.env.E2E_STUDENT_EMAIL
const studentPassword = process.env.E2E_STUDENT_PASSWORD
const transcriptCode = process.env.E2E_TRANSCRIPT_CODE

test('login page meets WCAG 2.2 AA checks', async ({ page }) => {
  await page.goto('/auth/login')
  const results = await new AxeBuilder({ page })
    .withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa'])
    .analyze()
  expect(results.violations).toEqual([])
})

test.describe('student journeys', () => {
  test.skip(!studentEmail || !studentPassword, 'Set E2E_STUDENT_EMAIL and E2E_STUDENT_PASSWORD to run authenticated smoke tests.')

  test.beforeEach(async ({ page }) => {
    await page.goto('/auth/login')
    await page.getByLabel('Email Address').fill(studentEmail!)
    await page.getByLabel('Password').fill(studentPassword!)
    await page.getByRole('button', { name: 'Sign In' }).click()
    await expect(page).toHaveURL(/\/dashboard/)
  })

  test('signs in and loads dashboard', async ({ page }) => {
    await expect(page.getByRole('heading', { name: /Dashboard|Welcome,/ })).toBeVisible()
  })

  test('shows grades and degree progress calculator', async ({ page }) => {
    await page.goto('/dashboard/grades')
    await expect(page.getByRole('heading', { name: 'My grades' })).toBeVisible()
    await expect(page.getByRole('heading', { name: 'Internship results' })).toBeVisible()
    await expect(page.getByRole('heading', { name: 'Academic course results' })).toBeVisible()
    await expect(page.getByRole('link', { name: /Internship Results/ })).toHaveCount(0)
    await page.goto('/dashboard/degree-progress')
    await expect(page.getByRole('heading', { name: 'Degree Progress' })).toBeVisible()
    await expect(page.getByText('Projected CGPA')).toBeVisible()
  })

  test('loads registration, attendance, and fees', async ({ page }) => {
    await page.goto('/dashboard/registration')
    await expect(page.getByRole('heading', { name: 'Course Registration' })).toBeVisible()
    await page.goto('/dashboard/attendance')
    await expect(page.getByRole('heading', { name: 'My Attendance' })).toBeVisible()
    await expect(page.getByRole('heading', { name: 'Session history' }).first()).toBeVisible()
    await expect(page.getByRole('link', { name: /Mark attendance/ })).toHaveCount(0)
    await page.goto('/dashboard/fees')
    await expect(page.getByRole('heading', { name: 'My fees' })).toBeVisible()
  })

  test('submits a student leave request', async ({ page }) => {
    await page.goto('/dashboard/leaves/new')
    const tomorrow = new Date()
    tomorrow.setDate(tomorrow.getDate() + 1)
    const date = tomorrow.toLocaleDateString('en-CA')
    const reason = `Playwright smoke test ${Date.now()}`
    await page.getByLabel('Reason for Leave').fill(reason)
    await page.getByLabel('From Date').fill(date)
    await page.getByLabel('To Date').fill(date)
    await page.getByRole('button', { name: 'Submit Request' }).click()
    await expect(page.getByRole('heading', { name: 'Leave Request Submitted!' })).toBeVisible()
  })

  test('verifies a transcript code', async ({ page }) => {
    test.skip(!transcriptCode, 'Set E2E_TRANSCRIPT_CODE to run transcript verification.')
    await page.goto(`/verify/${encodeURIComponent(transcriptCode!)}`)
    await expect(page.getByRole('heading', { name: 'Transcript Verification' })).toBeVisible()
    await expect(page.getByText('Verified authentic')).toBeVisible()
  })
})

test('preferences work with keyboard and persist across reloads', async ({ page }) => {
  await page.goto('/auth/login')
  await page.keyboard.press('Tab')
  await expect(page.getByRole('button', { name: 'Switch to dark mode' })).toBeFocused()
  await page.keyboard.press('Tab')
  await expect(page.getByLabel('Change language')).toBeFocused()
  await page.getByRole('button', { name: 'Switch to dark mode' }).click()
  await expect(page.getByRole('button', { name: 'Switch to light mode' })).toBeVisible()
  await expect(page.locator('html')).toHaveClass(/dark/)
  await page.getByLabel('Change language').selectOption('km')
  await expect(page.getByRole('button', { name: 'ប្តូរទៅរបៀបភ្លឺ' })).toBeVisible()
  const results = await new AxeBuilder({ page })
    .withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa'])
    .analyze()
  expect(results.violations).toEqual([])
  await page.reload()
  await expect(page.locator('html')).toHaveClass(/dark/)
  await expect(page.locator('html')).toHaveAttribute('lang', 'km')
})

test('transcript verification route renders a result or clear invalid-code error', async ({ page }) => {
  test.skip(!transcriptCode, 'Set E2E_TRANSCRIPT_CODE to check a real transcript.')
  await page.goto(`/verify/${encodeURIComponent(transcriptCode!)}`)
  await expect(page.getByRole('heading', { name: 'Transcript Verification' })).toBeVisible()
  await expect(page.getByText('Verified authentic')).toBeVisible()
})
