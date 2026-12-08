# SALMS Assignment Submission Template

## Part 1: Problem Understanding & Analysis

### Current Situation
- **Institution**: Northgate University
- **Context**: Manual/outdated attendance and leave tracking
- **Stakeholders Affected**: Students, Lecturers, HOD, Administrative Staff, Parents/Guardians

### Main Problems Identified

1. **Attendance Management Issues**
   - Manual roll call is time-consuming
   - No real-time attendance visibility
   - Difficulty tracking chronic absentees
   - Inaccurate or incomplete records

2. **Leave Management Issues**
   - Paper-based leave requests (prone to loss)
   - Slow approval processes
   - No centralized record keeping
   - Difficulty verifying medical certificates

3. **Administrative Challenges**
   - No automated warnings for low attendance
   - Difficulty generating reports
   - No student performance analytics
   - Manual data entry errors

### Business Impact
- ❌ Increased administrative workload
- ❌ Poor student engagement tracking
- ❌ Difficulty identifying at-risk students
- ❌ Inefficient resource allocation
- ❌ Compliance and audit issues

---

## Part 2: Stakeholder Analysis

### Stakeholder Identification & Analysis

| Stakeholder | Role | Interests | Power | Interest | Priority | Potential Conflicts |
|---|---|---|---|---|---|---|
| **Students** | End Users | Access attendance records, submit leaves easily | Low | High | High | May want more privacy; flexibility on attendance |
| **Lecturers** | Class Managers | Easy attendance marking, leave reviews | Medium | High | High | Workload concerns; system complexity |
| **HOD/Department Head** | Manager | Attendance analytics, identify issues | High | High | Critical | May enforce strict policies |
| **Administrative Staff** | Processors | Efficient workflows, accurate records | Medium | Medium | Medium | Manual data entry reduction desired |
| **IT Department** | Maintainers | System reliability, security, scalability | High | Medium | High | Budget/resource constraints |
| **Parents/Guardians** | Observers | Student attendance visibility | Low | Low | Low | Privacy concerns |

### Key Stakeholder Needs

**Students Need:**
- Simple, intuitive interface
- Mobile accessibility
- Transparent leave process
- Clear attendance information

**Lecturers Need:**
- Quick attendance marking (1-2 minutes per class)
- Leave decision workflow
- Class analytics
- Notification system

**HOD Needs:**
- Department-wide analytics dashboard
- At-risk student identification
- Generate compliance reports
- Policy enforcement capabilities

**Admin Staff Need:**
- Centralized leave processing
- Bulk operations capability
- Document management
- User management tools

---

## Part 3: Requirements Definition

### 3.1 Functional Requirements

#### Attendance Management (FR-ATT)
- **FR-ATT-01**: System shall allow lecturers to mark student attendance within 5 minutes of class start
- **FR-ATT-02**: System shall calculate and display real-time attendance percentage for each student per class
- **FR-ATT-03**: System shall generate automatic warning when attendance drops below 75% threshold
- **FR-ATT-04**: System shall maintain attendance records for minimum 7 years (compliance)
- **FR-ATT-05**: System shall support marking: Present, Absent, Late statuses

#### Leave Management (FR-LV)
- **FR-LV-01**: Students shall submit leave requests minimum 3 days in advance (or same-day for emergencies)
- **FR-LV-02**: System shall support 5 leave types: Sick, Personal, Emergency, Medical, Compassionate
- **FR-LV-03**: Medical leaves shall require certificate upload and verification
- **FR-LV-04**: Leave requests shall be auto-approved if submitted 7+ days in advance with valid reason
- **FR-LV-05**: Lecturers/HOD shall have final approval authority
- **FR-LV-06**: System shall send notifications at each leave status change

#### User Management (FR-USR)
- **FR-USR-01**: System shall support 5 roles: Student, Lecturer, HOD, Staff, Admin
- **FR-USR-02**: Each role shall have appropriate dashboard and permissions
- **FR-USR-03**: Admin shall manage user creation, editing, and deactivation
- **FR-USR-04**: System shall enforce role-based access control (RBAC)

#### Analytics & Reporting (FR-RPT)
- **FR-RPT-01**: System shall generate attendance reports (daily, weekly, semester)
- **FR-RPT-02**: System shall generate leave summary reports per student/department
- **FR-RPT-03**: HOD shall generate compliance reports for regulatory bodies
- **FR-RPT-04**: System shall identify and flag "at-risk" students (attendance < 60%)

### 3.2 Non-Functional Requirements

#### Performance (NFR-PERF)
- **NFR-PERF-01**: System shall load dashboards within 3 seconds on 4G connection
- **NFR-PERF-01**: Attendance marking shall complete within 2 seconds
- **NFR-PERF-03**: System shall support 5,000+ concurrent users during peak hours

#### Security (NFR-SEC)
- **NFR-SEC-01**: All data transmission shall use HTTPS encryption
- **NFR-SEC-02**: Passwords shall meet minimum 8 characters with complexity
- **NFR-SEC-03**: Session timeout after 30 minutes of inactivity
- **NFR-SEC-04**: System shall implement Row-Level Security (RLS) for data isolation
- **NFR-SEC-05**: Audit logs shall track all administrative actions

#### Usability (NFR-USE)
- **NFR-USE-01**: UI shall be responsive on mobile (375px width), tablet, desktop
- **NFR-USE-02**: System shall be usable by non-technical staff (10 minute training)
- **NFR-USE-03**: All forms shall validate input with clear error messages
- **NFR-USE-04**: System shall support accessibility standards (WCAG 2.1 Level AA)

#### Reliability (NFR-REL)
- **NFR-REL-01**: System uptime shall be 99.5% (max 3.6 hours downtime/month)
- **NFR-REL-02**: Database backups shall run daily with point-in-time recovery
- **NFR-REL-03**: Disaster recovery time objective (RTO) ≤ 4 hours

#### Scalability (NFR-SCAL)
- **NFR-SCAL-01**: System shall support growth to 10,000 students without redesign
- **NFR-SCAL-02**: Database queries shall complete within SLA even at 3x current load
- **NFR-SCAL-03**: Architecture shall support horizontal scaling of application servers

---

## Part 4: MoSCoW Prioritization

### Must Have (Critical - Phase 1: Months 1-3)
1. **Basic Attendance Marking** - Core functionality
   - Simple presence/absence marking
   - Real-time percentage display
   - Basic attendance reports

2. **Authentication & User Management** - Security foundation
   - Login/logout
   - Role-based access
   - User profiles

3. **Student Dashboard** - Primary interface
   - View attendance per class
   - Submit leave requests
   - View leave status

4. **Leave Request System** - Core workflow
   - Submit requests
   - Approval workflow
   - Status tracking

**Justification**: These form the MVP and directly solve core problems

### Should Have (Important - Phase 2: Months 4-6)
1. **Advanced Analytics** - Strategic insights
   - Department-level dashboards
   - At-risk student identification
   - Trend analysis

2. **Mobile Application** - Accessibility
   - Mobile-optimized web interface
   - Push notifications

3. **Medical Certificate Upload** - Leave enhancement
   - Document upload
   - Verification workflow

4. **Automated Notifications** - Communication
   - Email alerts for low attendance
   - Leave status updates

**Justification**: These improve usability and decision-making but not critical for launch

### Could Have (Nice-to-have - Phase 3: Months 7-9)
1. **Parent Portal** - Extended stakeholder access
2. **Integration with Email/Calendar** - Convenience
3. **SMS Notifications** - Additional channel
4. **Offline Mode** - Backup capability
5. **Multi-language Support** - Accessibility

**Justification**: These add value but can be implemented later

### Won't Have (Out of Scope - Future)
1. **Biometric Attendance** - Requires hardware
2. **AI Predictive Analytics** - Requires historical data
3. **Video Conferencing Integration** - Beyond scope
4. **Blockchain for Records** - Unnecessary complexity

---

## Part 5: Improve Poor Requirements

### Weak Requirements (Original) → Improved Requirements

#### Original: "System should track attendance"
**Problems**: Vague, unmeasurable, no acceptance criteria

**Improved Requirement**:
- **FR-ATT-02**: "System shall calculate and display individual student attendance percentage per class (number of classes attended / total classes) updated in real-time. System shall flag students with < 75% attendance with visual warning badge."
  - **Measurable**: Attendance % displayed to 1 decimal place
  - **Testable**: Verify calculation accuracy; test warning display
  - **Specific**: Identifies metric (75%) and visual indicator (badge)

---

#### Original: "Users should be able to request leave"
**Problems**: No process defined, no constraints

**Improved Requirement**:
- **FR-LV-01**: "Students shall submit leave requests through the system minimum 3 days before leave start date for planned leaves, or same day for emergencies. System shall reject requests submitted within 3 days without 'Emergency' designation. System shall auto-approve requests received ≥7 days in advance if reason is non-medical."
  - **Measurable**: 3-day window; 7-day auto-approval threshold
  - **Constraints**: Timeline requirements, emergency exception
  - **Process**: Clear submission rules and approval logic

---

#### Original: "Reports should be available"
**Problems**: No report types, frequency, or recipients specified

**Improved Requirement**:
- **FR-RPT-01**: "System shall generate three report types: (1) Daily Attendance Report - individual student attendance per class, (2) Weekly Summary - attendance trends with at-risk alerts, (3) Monthly Compliance Report - department-level metrics for regulatory submission. Reports shall be generated on-demand in PDF and CSV formats, and automatically emailed to HOD on Mondays 8 AM."
  - **Types**: Specific report formats defined
  - **Recipients**: Clear ownership
  - **Frequency**: Both on-demand and scheduled
  - **Format**: Deliverable format specified

---

#### Original: "System must be secure"
**Problems**: Non-specific security claim

**Improved Requirement**:
- **NFR-SEC-02**: "All authentication shall use password hash (bcrypt minimum 10 rounds). Sessions shall timeout after 30 minutes of inactivity. All data transmission to/from browser shall use HTTPS 1.3. Database shall implement Row-Level Security (RLS) to prevent users from accessing records outside their role scope. User action audit logs shall be maintained for minimum 2 years."
  - **Technical specification**: Concrete security measures
  - **Measurable**: Session timeout = 30 min; encryption standard specified
  - **Verifiable**: Audit trails enable verification

---

#### Original: "System should be user-friendly"
**Problems**: Subjective term, no criteria

**Improved Requirement**:
- **NFR-USE-02**: "System UI shall be usable by non-technical staff to mark attendance for 30-student class in <3 minutes without training. All forms shall display validation errors within 500ms and include clear help text (max 20 words) near each field. Dashboard shall load within 3 seconds on 4G connection (1.6 Mbps). Mobile view shall be functional on 375px width minimum."
  - **Measurable**: 3-minute task time; <500ms error display; 3-second load time
  - **Testable**: Can be validated with UX testing
  - **Specific**: Mobile breakpoint defined

---

#### Original: "System shall store attendance data"
**Problems**: No retention, security, or recovery requirements

**Improved Requirement**:
- **NFR-REL-02**: "System shall maintain complete attendance records for minimum 7 years (regulatory compliance). Database backups shall execute daily at 2 AM UTC with point-in-time recovery capability to restore any date within 30 days. Backup redundancy: primary + secondary geographic location. Recovery Time Objective (RTO) ≤ 4 hours; Recovery Point Objective (RPO) ≤ 1 hour."
  - **Retention**: 7 years specified with compliance reason
  - **Recovery**: RTO/RPO metrics define SLA
  - **Redundancy**: Geographic distribution specified

---

## Part 6: Design Traceability

### How Requirements Connect to Design

**Note**: Draw these diagrams by hand and photograph/scan them

#### Diagram 1: Attendance Marking Flow (Requirement → UI)

```
FR-ATT-01: "Mark attendance within 5 minutes"
           ↓
UI Component: Lecturer Class Dashboard
  - Shows enrolled students (list/grid)
  - Quick status buttons: Present | Absent | Late
  - Submit button (disabled until all marked)
  - Progress bar: "32/35 students marked"
  - Timer showing class duration

Database Schema:
  - attendance table (student_id, class_schedule_id, status, marked_at)
  - class_schedule table (class_id, date, time_start, time_end)
```

#### Diagram 2: Leave Request Workflow (Process → Implementation)

```
FR-LV-01: "Submit leave 3+ days in advance"
FR-LV-04: "Auto-approve if 7+ days and valid"
           ↓
Process Flow:
  [Student Fills Form]
  ↓
  [Validate: DateFrom >= Today + 3 days?]
     YES → [Check: DateFrom >= Today + 7 days AND has reason?]
              YES → [AUTO-APPROVE] → [Send notification]
              NO → [PENDING] → [Send to Lecturer]
     NO → [Is Emergency?]
             YES → [PENDING] → [Send to HOD]
             NO → [REJECT with message]
  ↓
Database:
  - leave_requests (student_id, type, reason, date_from, date_to, status)
  - leave_attachments (leave_request_id, file_url) for certificates
```

#### Diagram 3: At-Risk Student Identification (Analytics Requirement → Dashboard)

```
NFR-PERF: "Dashboard loads in 3 seconds"
FR-RPT-04: "Flag students with attendance < 60%"
           ↓
Dashboard Component: HOD Analytics
  - Query: attendance_reports WHERE percentage < 60%
  - Display: Red badge showing "24 At-Risk Students"
  - Card showing: Name | Attendance % | Last Class Attended | Department
  - Action buttons: Send Alert | Email Parent | Schedule Meeting

Optimization:
  - Pre-calculated percentage in attendance_reports table (materialized view)
  - Cached for 1 hour to meet 3-second load requirement
  - Indexed on: (percentage, department_id) for fast filtering
```

---

## Part 7: AI Usage & Collaboration Evidence

### How AI Assisted This Project

**Tool Used**: v0 (AI Code Generator by Vercel)

#### Phase 1: Requirements Analysis
- **Prompt**: "Analyze student attendance system requirements for university"
- **AI Output**: Stakeholder analysis, requirement identification
- **My Decision**: Refined and prioritized; added specific metrics

#### Phase 2: Database Design
- **Prompt**: "Design PostgreSQL schema for attendance & leave management with RLS policies"
- **AI Output**: 12 tables with relationships, security policies
- **My Decision**: Validated schema against requirements; ensured GDPR compliance

#### Phase 3: UI/UX Design
- **Prompt**: "Create professional education dashboard UI with charts and metrics"
- **AI Output**: React components with Recharts, modern styling
- **My Decision**: Reviewed accessibility; ensured mobile responsiveness

#### Phase 4: API & Authentication
- **Prompt**: "Implement Supabase authentication with role-based access control"
- **AI Output**: Auth flows, middleware, RLS policies
- **My Decision**: Tested security; added audit logging

### Key Decisions Made (Not by AI)
1. ✓ Chose PostgreSQL over NoSQL for relational integrity
2. ✓ Implemented Row-Level Security instead of application-level checks
3. ✓ Selected 75% attendance threshold (industry standard)
4. ✓ Designed leave auto-approval logic for efficiency
5. ✓ Created role hierarchy: Admin > HOD > Lecturer/Staff > Student

---

## Part 8: Personal Reflection

### What I Learned From This Project

This requirements analysis exercise taught me the critical importance of translating real-world problems into precise, measurable specifications. Initially, I approached the project by jumping straight to building features, but the requirements analysis phase forced me to slow down and ask "why?" for each component.

The most impactful learning was understanding stakeholder conflicts—for example, students prefer flexible attendance policies, but HODs need strict enforcement for compliance. Documenting these tensions explicitly in the MoSCoW prioritization helped find balanced solutions rather than building a system that satisfied no one.

I also discovered that poorly written requirements (like "system should be user-friendly") aren't just vague—they set projects up for failure because there's no objective measure of success. The exercise of improving weak requirements showed me how specificity directly enables testing and validation.

Finally, this project highlighted that good system design isn't about having the most features; it's about solving the right problems for the right people at the right time. The "Must Have" vs "Could Have" distinction prevented scope creep and kept the design focused on core value delivery.

---

## Appendix: Reference Materials

### A. System Features Built (For Reference)
- Professional dashboard with real-time metrics
- Attendance tracking with visual analytics
- Leave management workflow
- Role-based access control
- Responsive mobile design

### B. Technology Stack
- **Frontend**: Next.js 16, React 19, Tailwind CSS
- **Backend**: Node.js, Supabase PostgreSQL
- **Authentication**: Email/password with JWT sessions
- **Security**: Row-Level Security, HTTPS, input validation

### C. Database Schema Summary
```
Core Tables:
- users (id, email, full_name, role, department)
- students (id, user_id, student_id_number, major, year_of_study)
- lecturers (id, user_id, department, specialization)
- classes (id, course_code, course_name, lecturer_id, semester)
- attendance (id, student_id, class_schedule_id, status)
- leave_requests (id, student_id, type, reason, date_from, date_to, status)
- attendance_reports (id, student_id, class_id, percentage, status)
```

---

**Document Completion Date**: [Your Date]
**Student Name**: [Your Name]
**University**: Northgate University
**Course**: Requirements Analysis & System Design
