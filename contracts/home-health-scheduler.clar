;; title: home-health-scheduler
;; version: 1.0.0
;; summary: Home healthcare visit scheduling and coordination system
;; description: Manages home healthcare visits, care team coordination, visit documentation,
;;              medication administration tracking, and patient progress monitoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-input (err u105))

;; Visit status constants
(define-constant status-scheduled u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Provider role constants
(define-constant role-nurse u1)
(define-constant role-therapist u2)
(define-constant role-aide u3)
(define-constant role-specialist u4)

;; Data Variables
(define-data-var visit-id-nonce uint u0)
(define-data-var patient-id-nonce uint u0)
(define-data-var provider-id-nonce uint u0)
(define-data-var medication-log-nonce uint u0)

;; Data Maps

;; Patient records
(define-map patients
  { patient-id: uint }
  {
    name: (string-ascii 100),
    address: (string-ascii 200),
    contact: (string-ascii 50),
    registered-by: principal,
    registered-at: uint,
    active: bool
  }
)

;; Healthcare provider records
(define-map providers
  { provider-id: uint }
  {
    name: (string-ascii 100),
    role: uint,
    license-number: (string-ascii 50),
    contact: (string-ascii 50),
    registered-by: principal,
    registered-at: uint,
    active: bool
  }
)

;; Visit schedules and records
(define-map visits
  { visit-id: uint }
  {
    patient-id: uint,
    provider-id: uint,
    scheduled-time: uint,
    visit-duration: uint,
    visit-type: (string-ascii 50),
    status: uint,
    location: (string-ascii 200),
    created-by: principal,
    created-at: uint,
    completed-at: (optional uint)
  }
)

;; Visit documentation
(define-map visit-documentation
  { visit-id: uint }
  {
    vital-signs: (string-ascii 200),
    assessment-notes: (string-ascii 500),
    services-provided: (string-ascii 300),
    patient-condition: (string-ascii 300),
    follow-up-needed: bool,
    documented-by: principal,
    documented-at: uint
  }
)

;; Medication administration records
(define-map medication-logs
  { log-id: uint }
  {
    visit-id: uint,
    patient-id: uint,
    medication-name: (string-ascii 100),
    dosage: (string-ascii 50),
    administration-time: uint,
    administered-by: uint,
    notes: (string-ascii 300)
  }
)

;; Patient progress tracking
(define-map progress-reports
  { patient-id: uint, report-date: uint }
  {
    health-score: uint,
    functional-status: (string-ascii 200),
    goals-achieved: (string-ascii 300),
    care-plan-notes: (string-ascii 400),
    reported-by: principal
  }
)

;; Care team assignments
(define-map care-team-assignments
  { patient-id: uint, provider-id: uint }
  {
    assigned-at: uint,
    assigned-by: principal,
    role: uint,
    active: bool
  }
)

;; Public Functions

;; Register a new patient
(define-public (register-patient (name (string-ascii 100)) (address (string-ascii 200)) (contact (string-ascii 50)))
  (let
    (
      (new-patient-id (+ (var-get patient-id-nonce) u1))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len address) u0) err-invalid-input)
    
    (map-set patients
      { patient-id: new-patient-id }
      {
        name: name,
        address: address,
        contact: contact,
        registered-by: tx-sender,
        registered-at: block-height,
        active: true
      }
    )
    (var-set patient-id-nonce new-patient-id)
    (ok new-patient-id)
  )
)

;; Register a healthcare provider
(define-public (register-provider (name (string-ascii 100)) (role uint) (license-number (string-ascii 50)) (contact (string-ascii 50)))
  (let
    (
      (new-provider-id (+ (var-get provider-id-nonce) u1))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len license-number) u0) err-invalid-input)
    (asserts! (or (is-eq role role-nurse) (is-eq role role-therapist) (is-eq role role-aide) (is-eq role role-specialist)) err-invalid-input)
    
    (map-set providers
      { provider-id: new-provider-id }
      {
        name: name,
        role: role,
        license-number: license-number,
        contact: contact,
        registered-by: tx-sender,
        registered-at: block-height,
        active: true
      }
    )
    (var-set provider-id-nonce new-provider-id)
    (ok new-provider-id)
  )
)

;; Schedule a home healthcare visit
(define-public (schedule-visit (patient-id uint) (provider-id uint) (scheduled-time uint) (visit-duration uint) (visit-type (string-ascii 50)) (location (string-ascii 200)))
  (let
    (
      (new-visit-id (+ (var-get visit-id-nonce) u1))
      (patient-data (map-get? patients { patient-id: patient-id }))
      (provider-data (map-get? providers { provider-id: provider-id }))
    )
    (asserts! (is-some patient-data) err-not-found)
    (asserts! (is-some provider-data) err-not-found)
    (asserts! (> visit-duration u0) err-invalid-input)
    (asserts! (> (len visit-type) u0) err-invalid-input)
    
    (map-set visits
      { visit-id: new-visit-id }
      {
        patient-id: patient-id,
        provider-id: provider-id,
        scheduled-time: scheduled-time,
        visit-duration: visit-duration,
        visit-type: visit-type,
        status: status-scheduled,
        location: location,
        created-by: tx-sender,
        created-at: block-height,
        completed-at: none
      }
    )
    (var-set visit-id-nonce new-visit-id)
    (ok new-visit-id)
  )
)

;; Update visit status
(define-public (update-visit-status (visit-id uint) (new-status uint))
  (let
    (
      (visit-data (unwrap! (map-get? visits { visit-id: visit-id }) err-not-found))
    )
    (asserts! (or (is-eq new-status status-scheduled) 
                  (is-eq new-status status-in-progress) 
                  (is-eq new-status status-completed) 
                  (is-eq new-status status-cancelled)) err-invalid-status)
    
    (map-set visits
      { visit-id: visit-id }
      (merge visit-data {
        status: new-status,
        completed-at: (if (is-eq new-status status-completed) (some block-height) (get completed-at visit-data))
      })
    )
    (ok true)
  )
)

;; Document a visit
(define-public (document-visit 
    (visit-id uint) 
    (vital-signs (string-ascii 200)) 
    (assessment-notes (string-ascii 500)) 
    (services-provided (string-ascii 300)) 
    (patient-condition (string-ascii 300)) 
    (follow-up-needed bool))
  (let
    (
      (visit-data (unwrap! (map-get? visits { visit-id: visit-id }) err-not-found))
    )
    (asserts! (is-eq (get status visit-data) status-completed) err-invalid-status)
    
    (map-set visit-documentation
      { visit-id: visit-id }
      {
        vital-signs: vital-signs,
        assessment-notes: assessment-notes,
        services-provided: services-provided,
        patient-condition: patient-condition,
        follow-up-needed: follow-up-needed,
        documented-by: tx-sender,
        documented-at: block-height
      }
    )
    (ok true)
  )
)

;; Log medication administration
(define-public (log-medication 
    (visit-id uint) 
    (patient-id uint) 
    (medication-name (string-ascii 100)) 
    (dosage (string-ascii 50)) 
    (administered-by uint) 
    (notes (string-ascii 300)))
  (let
    (
      (new-log-id (+ (var-get medication-log-nonce) u1))
      (visit-data (unwrap! (map-get? visits { visit-id: visit-id }) err-not-found))
      (provider-data (unwrap! (map-get? providers { provider-id: administered-by }) err-not-found))
    )
    (asserts! (is-eq (get patient-id visit-data) patient-id) err-invalid-input)
    (asserts! (> (len medication-name) u0) err-invalid-input)
    (asserts! (> (len dosage) u0) err-invalid-input)
    
    (map-set medication-logs
      { log-id: new-log-id }
      {
        visit-id: visit-id,
        patient-id: patient-id,
        medication-name: medication-name,
        dosage: dosage,
        administration-time: block-height,
        administered-by: administered-by,
        notes: notes
      }
    )
    (var-set medication-log-nonce new-log-id)
    (ok new-log-id)
  )
)

;; Record patient progress
(define-public (record-progress 
    (patient-id uint) 
    (health-score uint) 
    (functional-status (string-ascii 200)) 
    (goals-achieved (string-ascii 300)) 
    (care-plan-notes (string-ascii 400)))
  (let
    (
      (patient-data (unwrap! (map-get? patients { patient-id: patient-id }) err-not-found))
    )
    (asserts! (<= health-score u100) err-invalid-input)
    
    (map-set progress-reports
      { patient-id: patient-id, report-date: block-height }
      {
        health-score: health-score,
        functional-status: functional-status,
        goals-achieved: goals-achieved,
        care-plan-notes: care-plan-notes,
        reported-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Assign provider to care team
(define-public (assign-to-care-team (patient-id uint) (provider-id uint) (role uint))
  (let
    (
      (patient-data (unwrap! (map-get? patients { patient-id: patient-id }) err-not-found))
      (provider-data (unwrap! (map-get? providers { provider-id: provider-id }) err-not-found))
    )
    (asserts! (or (is-eq role role-nurse) (is-eq role role-therapist) (is-eq role role-aide) (is-eq role role-specialist)) err-invalid-input)
    
    (map-set care-team-assignments
      { patient-id: patient-id, provider-id: provider-id }
      {
        assigned-at: block-height,
        assigned-by: tx-sender,
        role: role,
        active: true
      }
    )
    (ok true)
  )
)

;; Deactivate patient record
(define-public (deactivate-patient (patient-id uint))
  (let
    (
      (patient-data (unwrap! (map-get? patients { patient-id: patient-id }) err-not-found))
    )
    (map-set patients
      { patient-id: patient-id }
      (merge patient-data { active: false })
    )
    (ok true)
  )
)

;; Deactivate provider
(define-public (deactivate-provider (provider-id uint))
  (let
    (
      (provider-data (unwrap! (map-get? providers { provider-id: provider-id }) err-not-found))
    )
    (map-set providers
      { provider-id: provider-id }
      (merge provider-data { active: false })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get patient information
(define-read-only (get-patient (patient-id uint))
  (ok (unwrap! (map-get? patients { patient-id: patient-id }) err-not-found))
)

;; Get provider information
(define-read-only (get-provider (provider-id uint))
  (ok (unwrap! (map-get? providers { provider-id: provider-id }) err-not-found))
)

;; Get visit details
(define-read-only (get-visit (visit-id uint))
  (ok (unwrap! (map-get? visits { visit-id: visit-id }) err-not-found))
)

;; Get visit documentation
(define-read-only (get-visit-documentation (visit-id uint))
  (ok (unwrap! (map-get? visit-documentation { visit-id: visit-id }) err-not-found))
)

;; Get medication log
(define-read-only (get-medication-log (log-id uint))
  (ok (unwrap! (map-get? medication-logs { log-id: log-id }) err-not-found))
)

;; Get progress report
(define-read-only (get-progress-report (patient-id uint) (report-date uint))
  (ok (unwrap! (map-get? progress-reports { patient-id: patient-id, report-date: report-date }) err-not-found))
)

;; Get care team assignment
(define-read-only (get-care-team-assignment (patient-id uint) (provider-id uint))
  (ok (unwrap! (map-get? care-team-assignments { patient-id: patient-id, provider-id: provider-id }) err-not-found))
)

;; Get current nonce values
(define-read-only (get-visit-count)
  (ok (var-get visit-id-nonce))
)

(define-read-only (get-patient-count)
  (ok (var-get patient-id-nonce))
)

(define-read-only (get-provider-count)
  (ok (var-get provider-id-nonce))
)

(define-read-only (get-medication-log-count)
  (ok (var-get medication-log-nonce))
)

