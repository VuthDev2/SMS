export function gradePointFromPercentage(percentage: number) {
  if (percentage >= 90) return 4
  if (percentage >= 80) return 3
  if (percentage >= 70) return 2
  if (percentage >= 60) return 1
  return 0
}
