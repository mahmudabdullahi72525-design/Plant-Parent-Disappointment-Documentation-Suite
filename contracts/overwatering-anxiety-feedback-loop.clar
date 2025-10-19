;; Overwatering Anxiety Feedback Loop Contract
;; Measures the correlation between plant care research intensity and actual plant mortality rates
;; This contract tracks the psychological aspects of plant care and their correlation with plant outcomes

;; Contract constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant MAX_ANXIETY_LEVEL u10)
(define-constant MIN_ANXIETY_LEVEL u1)
(define-constant DAYS_IN_WEEK u7)
(define-constant MAX_RESEARCH_HOURS u24)

;; Error constants
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_ANXIETY_LEVEL (err u101))
(define-constant ERR_INVALID_RESEARCH_HOURS (err u102))
(define-constant ERR_PLANT_NOT_FOUND (err u103))
(define-constant ERR_INVALID_WATERING_FREQUENCY (err u104))
(define-constant ERR_ALREADY_RECORDED_TODAY (err u105))
(define-constant ERR_INSUFFICIENT_DATA (err u106))

;; Data structures
(define-map plant-care-records 
  { plant-id: uint, date: uint }
  {
    anxiety-level: uint,
    research-hours: uint,
    watering-frequency: uint,
    plant-health-score: uint,
    care-confidence: uint
  }
)

(define-map plant-profiles
  { plant-id: uint }
  {
    owner: principal,
    plant-type: (string-ascii 50),
    initial-health: uint,
    purchase-date: uint,
    is-alive: bool,
    death-date: (optional uint),
    total-research-hours: uint,
    average-anxiety: uint
  }
)

(define-map daily-anxiety-logs
  { owner: principal, date: uint }
  {
    morning-anxiety: uint,
    evening-anxiety: uint,
    research-session-count: uint,
    watering-decisions-changed: uint
  }
)

(define-map research-intensity-correlation
  { owner: principal }
  {
    total-plants: uint,
    plants-survived: uint,
    plants-died: uint,
    total-research-hours: uint,
    average-research-per-plant: uint,
    correlation-coefficient: int
  }
)

;; Data variables
(define-data-var next-plant-id uint u1)
(define-data-var total-records uint u0)
(define-data-var global-anxiety-average uint u5)

;; Public functions

;; Register a new plant for tracking
(define-public (register-plant (plant-type (string-ascii 50)) (initial-health uint))
  (let (
    (plant-id (var-get next-plant-id))
    (current-date stacks-block-height)
  )
    (asserts! (and (>= initial-health u1) (<= initial-health u10)) ERR_INVALID_ANXIETY_LEVEL)
    (map-set plant-profiles
      { plant-id: plant-id }
      {
        owner: tx-sender,
        plant-type: plant-type,
        initial-health: initial-health,
        purchase-date: current-date,
        is-alive: true,
        death-date: none,
        total-research-hours: u0,
        average-anxiety: u5
      }
    )
    (var-set next-plant-id (+ plant-id u1))
    (ok plant-id)
  )
)

;; Record daily plant care anxiety and research data
(define-public (record-daily-care-data 
  (plant-id uint) 
  (anxiety-level uint) 
  (research-hours uint) 
  (watering-frequency uint)
  (plant-health-score uint)
  (care-confidence uint)
)
  (let (
    (current-date stacks-block-height)
    (plant-profile (unwrap! (map-get? plant-profiles { plant-id: plant-id }) ERR_PLANT_NOT_FOUND))
  )
    (asserts! (is-eq (get owner plant-profile) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (and (>= anxiety-level MIN_ANXIETY_LEVEL) (<= anxiety-level MAX_ANXIETY_LEVEL)) ERR_INVALID_ANXIETY_LEVEL)
    (asserts! (<= research-hours MAX_RESEARCH_HOURS) ERR_INVALID_RESEARCH_HOURS)
    (asserts! (and (>= watering-frequency u0) (<= watering-frequency u10)) ERR_INVALID_WATERING_FREQUENCY)
    (asserts! (is-none (map-get? plant-care-records { plant-id: plant-id, date: current-date })) ERR_ALREADY_RECORDED_TODAY)
    
    ;; Store the daily care record
    (map-set plant-care-records
      { plant-id: plant-id, date: current-date }
      {
        anxiety-level: anxiety-level,
        research-hours: research-hours,
        watering-frequency: watering-frequency,
        plant-health-score: plant-health-score,
        care-confidence: care-confidence
      }
    )
    
    ;; Update plant profile with accumulated data
    (map-set plant-profiles
      { plant-id: plant-id }
      (merge plant-profile {
        total-research-hours: (+ (get total-research-hours plant-profile) research-hours),
        average-anxiety: (/ (+ (get average-anxiety plant-profile) anxiety-level) u2)
      })
    )
    
    (var-set total-records (+ (var-get total-records) u1))
    (ok true)
  )
)

;; Record morning and evening anxiety levels
(define-public (log-daily-anxiety (morning-anxiety uint) (evening-anxiety uint) (research-sessions uint) (watering-changes uint))
  (let (
    (current-date stacks-block-height)
  )
    (asserts! (and (>= morning-anxiety MIN_ANXIETY_LEVEL) (<= morning-anxiety MAX_ANXIETY_LEVEL)) ERR_INVALID_ANXIETY_LEVEL)
    (asserts! (and (>= evening-anxiety MIN_ANXIETY_LEVEL) (<= evening-anxiety MAX_ANXIETY_LEVEL)) ERR_INVALID_ANXIETY_LEVEL)
    
    (map-set daily-anxiety-logs
      { owner: tx-sender, date: current-date }
      {
        morning-anxiety: morning-anxiety,
        evening-anxiety: evening-anxiety,
        research-session-count: research-sessions,
        watering-decisions-changed: watering-changes
      }
    )
    (ok true)
  )
)

;; Mark a plant as deceased and analyze the failure
(define-public (record-plant-death (plant-id uint))
  (let (
    (plant-profile (unwrap! (map-get? plant-profiles { plant-id: plant-id }) ERR_PLANT_NOT_FOUND))
    (current-date stacks-block-height)
  )
    (asserts! (is-eq (get owner plant-profile) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-alive plant-profile) ERR_PLANT_NOT_FOUND)
    
    ;; Update plant profile to record death
    (map-set plant-profiles
      { plant-id: plant-id }
      (merge plant-profile {
        is-alive: false,
        death-date: (some current-date)
      })
    )
    
    ;; Update correlation data
    (update-research-correlation tx-sender false)
    (ok true)
  )
)

;; Calculate and update research intensity correlation for a user
(define-private (update-research-correlation (owner principal) (plant-survived bool))
  (let (
    (current-correlation (default-to 
      { total-plants: u0, plants-survived: u0, plants-died: u0, total-research-hours: u0, average-research-per-plant: u0, correlation-coefficient: 0 }
      (map-get? research-intensity-correlation { owner: owner })
    ))
  )
    (map-set research-intensity-correlation
      { owner: owner }
      {
        total-plants: (+ (get total-plants current-correlation) u1),
        plants-survived: (if plant-survived 
          (+ (get plants-survived current-correlation) u1)
          (get plants-survived current-correlation)
        ),
        plants-died: (if plant-survived
          (get plants-died current-correlation)
          (+ (get plants-died current-correlation) u1)
        ),
        total-research-hours: (get total-research-hours current-correlation),
        average-research-per-plant: (get average-research-per-plant current-correlation),
        correlation-coefficient: (calculate-correlation-coefficient owner)
      }
    )
  )
)

;; Read-only functions

;; Get plant profile information
(define-read-only (get-plant-profile (plant-id uint))
  (map-get? plant-profiles { plant-id: plant-id })
)

;; Get daily care record for a specific plant and date
(define-read-only (get-care-record (plant-id uint) (date uint))
  (map-get? plant-care-records { plant-id: plant-id, date: date })
)

;; Get daily anxiety log for a user and date
(define-read-only (get-anxiety-log (owner principal) (date uint))
  (map-get? daily-anxiety-logs { owner: owner, date: date })
)

;; Get research intensity correlation data for a user
(define-read-only (get-research-correlation (owner principal))
  (map-get? research-intensity-correlation { owner: owner })
)

;; Calculate average anxiety level for a plant over time
(define-read-only (calculate-plant-anxiety-average (plant-id uint) (days-back uint))
  (let (
    (plant-profile (unwrap! (map-get? plant-profiles { plant-id: plant-id }) ERR_PLANT_NOT_FOUND))
  )
    (ok (get average-anxiety plant-profile))
  )
)

;; Get correlation coefficient between research hours and plant survival
(define-read-only (get-survival-research-correlation (owner principal))
  (let (
    (correlation-data (unwrap! (map-get? research-intensity-correlation { owner: owner }) ERR_INSUFFICIENT_DATA))
  )
    (if (> (get total-plants correlation-data) u2)
      (ok (get correlation-coefficient correlation-data))
      ERR_INSUFFICIENT_DATA
    )
  )
)

;; Private helper functions

;; Calculate correlation coefficient (simplified implementation)
(define-private (calculate-correlation-coefficient (owner principal))
  (let (
    (correlation-data (default-to 
      { total-plants: u0, plants-survived: u0, plants-died: u0, total-research-hours: u0, average-research-per-plant: u0, correlation-coefficient: 0 }
      (map-get? research-intensity-correlation { owner: owner })
    ))
    (survival-rate (if (> (get total-plants correlation-data) u0)
      (/ (* (get plants-survived correlation-data) u100) (get total-plants correlation-data))
      u0
    ))
  )
    ;; Simplified correlation: negative correlation if high research but low survival
    (if (and (> (get average-research-per-plant correlation-data) u5) (< survival-rate u50))
      -50 ;; Negative correlation
      (if (and (< (get average-research-per-plant correlation-data) u3) (> survival-rate u70))
        25 ;; Positive correlation
        0  ;; Neutral correlation
      )
    )
  )
)
