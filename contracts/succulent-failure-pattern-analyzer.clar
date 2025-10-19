;; Succulent Failure Pattern Analyzer Contract
;; Documents how even the most "unkillable" plants become casualties of good intentions
;; This contract analyzes failure patterns across different succulent species and care approaches

;; Contract constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant MAX_CONFIDENCE_LEVEL u10)
(define-constant MIN_CONFIDENCE_LEVEL u1)
(define-constant MAX_HEALTH_SCORE u10)
(define-constant MIN_HEALTH_SCORE u1)
(define-constant WATERING_THRESHOLD_DAYS u14)

;; Error constants
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_INVALID_CONFIDENCE_LEVEL (err u201))
(define-constant ERR_INVALID_HEALTH_SCORE (err u202))
(define-constant ERR_SUCCULENT_NOT_FOUND (err u203))
(define-constant ERR_INVALID_ENVIRONMENTAL_DATA (err u204))
(define-constant ERR_ALREADY_RECORDED (err u205))
(define-constant ERR_INSUFFICIENT_DATA (err u206))
(define-constant ERR_SUCCULENT_ALREADY_DEAD (err u207))

;; Data structures
(define-map succulent-profiles
  { succulent-id: uint }
  {
    owner: principal,
    species: (string-ascii 50),
    purchase-confidence: uint,
    initial-health: uint,
    purchase-date: uint,
    is-alive: bool,
    failure-date: (optional uint),
    failure-cause: (optional (string-ascii 100)),
    days-survived: uint,
    total-care-deviations: uint
  }
)

(define-map care-routine-deviations
  { succulent-id: uint, date: uint }
  {
    recommended-watering: uint,
    actual-watering: uint,
    recommended-sunlight: uint,
    actual-sunlight: uint,
    soil-moisture-level: uint,
    owner-anxiety: uint,
    deviation-severity: uint
  }
)

(define-map environmental-conditions
  { succulent-id: uint, date: uint }
  {
    temperature: uint,
    humidity: uint,
    sunlight-hours: uint,
    air-circulation: uint,
    seasonal-adjustment: bool
  }
)

(define-map failure-pattern-analysis
  { species: (string-ascii 50) }
  {
    total-specimens: uint,
    total-failures: uint,
    average-survival-days: uint,
    most-common-failure: (string-ascii 100),
    confidence-vs-survival-correlation: int,
    overcare-failure-rate: uint
  }
)

(define-map owner-care-patterns
  { owner: principal }
  {
    total-succulents: uint,
    successful-survivals: uint,
    overwatering-failures: uint,
    underwatering-failures: uint,
    sunlight-failures: uint,
    overcare-tendency: uint,
    learning-curve-score: uint
  }
)

;; Data variables
(define-data-var next-succulent-id uint u1)
(define-data-var total-failure-records uint u0)
(define-data-var global-overcare-rate uint u65)

;; Public functions

;; Register a new succulent for failure pattern tracking
(define-public (register-succulent 
  (species (string-ascii 50)) 
  (purchase-confidence uint) 
  (initial-health uint)
)
  (let (
    (succulent-id (var-get next-succulent-id))
    (current-date stacks-block-height)
  )
    (asserts! (and (>= purchase-confidence MIN_CONFIDENCE_LEVEL) (<= purchase-confidence MAX_CONFIDENCE_LEVEL)) ERR_INVALID_CONFIDENCE_LEVEL)
    (asserts! (and (>= initial-health MIN_HEALTH_SCORE) (<= initial-health MAX_HEALTH_SCORE)) ERR_INVALID_HEALTH_SCORE)
    
    ;; Create succulent profile
    (map-set succulent-profiles
      { succulent-id: succulent-id }
      {
        owner: tx-sender,
        species: species,
        purchase-confidence: purchase-confidence,
        initial-health: initial-health,
        purchase-date: current-date,
        is-alive: true,
        failure-date: none,
        failure-cause: none,
        days-survived: u0,
        total-care-deviations: u0
      }
    )
    
    ;; Update owner care patterns
    (update-owner-patterns tx-sender true)
    (var-set next-succulent-id (+ succulent-id u1))
    (ok succulent-id)
  )
)

;; Record care routine deviations from recommended practices
(define-public (record-care-deviation
  (succulent-id uint)
  (recommended-watering uint)
  (actual-watering uint)
  (recommended-sunlight uint)
  (actual-sunlight uint)
  (soil-moisture uint)
  (anxiety-level uint)
)
  (let (
    (current-date stacks-block-height)
    (succulent-profile (unwrap! (map-get? succulent-profiles { succulent-id: succulent-id }) ERR_SUCCULENT_NOT_FOUND))
    (deviation-severity (calculate-deviation-severity recommended-watering actual-watering recommended-sunlight actual-sunlight))
  )
    (asserts! (is-eq (get owner succulent-profile) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-alive succulent-profile) ERR_SUCCULENT_ALREADY_DEAD)
    (asserts! (<= soil-moisture u100) ERR_INVALID_ENVIRONMENTAL_DATA)
    (asserts! (is-none (map-get? care-routine-deviations { succulent-id: succulent-id, date: current-date })) ERR_ALREADY_RECORDED)
    
    ;; Record the deviation
    (map-set care-routine-deviations
      { succulent-id: succulent-id, date: current-date }
      {
        recommended-watering: recommended-watering,
        actual-watering: actual-watering,
        recommended-sunlight: recommended-sunlight,
        actual-sunlight: actual-sunlight,
        soil-moisture-level: soil-moisture,
        owner-anxiety: anxiety-level,
        deviation-severity: deviation-severity
      }
    )
    
    ;; Update succulent profile with deviation count
    (map-set succulent-profiles
      { succulent-id: succulent-id }
      (merge succulent-profile {
        total-care-deviations: (+ (get total-care-deviations succulent-profile) u1)
      })
    )
    
    (ok true)
  )
)

;; Record environmental conditions affecting the succulent
(define-public (record-environmental-conditions
  (succulent-id uint)
  (temperature uint)
  (humidity uint)
  (sunlight-hours uint)
  (air-circulation uint)
  (seasonal-adjustment bool)
)
  (let (
    (current-date stacks-block-height)
    (succulent-profile (unwrap! (map-get? succulent-profiles { succulent-id: succulent-id }) ERR_SUCCULENT_NOT_FOUND))
  )
    (asserts! (is-eq (get owner succulent-profile) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (and (<= temperature u50) (<= humidity u100) (<= sunlight-hours u24)) ERR_INVALID_ENVIRONMENTAL_DATA)
    
    (map-set environmental-conditions
      { succulent-id: succulent-id, date: current-date }
      {
        temperature: temperature,
        humidity: humidity,
        sunlight-hours: sunlight-hours,
        air-circulation: air-circulation,
        seasonal-adjustment: seasonal-adjustment
      }
    )
    (ok true)
  )
)

;; Document succulent failure with post-mortem analysis
(define-public (record-succulent-failure
  (succulent-id uint)
  (failure-cause (string-ascii 100))
)
  (let (
    (succulent-profile (unwrap! (map-get? succulent-profiles { succulent-id: succulent-id }) ERR_SUCCULENT_NOT_FOUND))
    (current-date stacks-block-height)
    (days-survived (calculate-survival-days (get purchase-date succulent-profile) current-date))
  )
    (asserts! (is-eq (get owner succulent-profile) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-alive succulent-profile) ERR_SUCCULENT_ALREADY_DEAD)
    
    ;; Update succulent profile with failure information
    (map-set succulent-profiles
      { succulent-id: succulent-id }
      (merge succulent-profile {
        is-alive: false,
        failure-date: (some current-date),
        failure-cause: (some failure-cause),
        days-survived: days-survived
      })
    )
    
    ;; Update species failure patterns
    (update-species-failure-patterns (get species succulent-profile) failure-cause days-survived)
    
    ;; Update owner care patterns
    (update-owner-patterns tx-sender false)
    (var-set total-failure-records (+ (var-get total-failure-records) u1))
    (ok true)
  )
)

;; Analyze and predict failure likelihood based on care patterns
(define-public (analyze-failure-risk (succulent-id uint))
  (let (
    (succulent-profile (unwrap! (map-get? succulent-profiles { succulent-id: succulent-id }) ERR_SUCCULENT_NOT_FOUND))
    (owner-patterns (unwrap! (map-get? owner-care-patterns { owner: (get owner succulent-profile) }) ERR_INSUFFICIENT_DATA))
    (species-patterns (unwrap! (map-get? failure-pattern-analysis { species: (get species succulent-profile) }) ERR_INSUFFICIENT_DATA))
  )
    (asserts! (is-eq (get owner succulent-profile) tx-sender) ERR_NOT_AUTHORIZED)
    
    (let (
      (overcare-risk (get overcare-tendency owner-patterns))
      (species-failure-rate (get overcare-failure-rate species-patterns))
      (deviation-risk (* (get total-care-deviations succulent-profile) u10))
      (combined-risk (+ overcare-risk species-failure-rate deviation-risk))
    )
      (ok (if (> combined-risk u80) u90 (if (> combined-risk u50) u70 u30)))
    )
  )
)

;; Private helper functions

;; Calculate deviation severity based on care differences
(define-private (calculate-deviation-severity (rec-water uint) (actual-water uint) (rec-sun uint) (actual-sun uint))
  (let (
    (water-deviation (if (> actual-water rec-water) (- actual-water rec-water) (- rec-water actual-water)))
    (sun-deviation (if (> actual-sun rec-sun) (- actual-sun rec-sun) (- rec-sun actual-sun)))
  )
    (+ water-deviation sun-deviation)
  )
)

;; Calculate days survived
(define-private (calculate-survival-days (purchase-date uint) (failure-date uint))
  (if (> failure-date purchase-date)
    (- failure-date purchase-date)
    u0
  )
)

;; Update species failure pattern analysis
(define-private (update-species-failure-patterns (species (string-ascii 50)) (failure-cause (string-ascii 100)) (days-survived uint))
  (let (
    (current-analysis (default-to 
      { total-specimens: u0, total-failures: u0, average-survival-days: u0, most-common-failure: "", confidence-vs-survival-correlation: 0, overcare-failure-rate: u0 }
      (map-get? failure-pattern-analysis { species: species })
    ))
  )
    (map-set failure-pattern-analysis
      { species: species }
      {
        total-specimens: (get total-specimens current-analysis),
        total-failures: (+ (get total-failures current-analysis) u1),
        average-survival-days: (/ (+ (* (get average-survival-days current-analysis) (get total-failures current-analysis)) days-survived) (+ (get total-failures current-analysis) u1)),
        most-common-failure: failure-cause,
        confidence-vs-survival-correlation: (get confidence-vs-survival-correlation current-analysis),
        overcare-failure-rate: (if (or (is-eq failure-cause "overwatering") (is-eq failure-cause "too much attention"))
          (+ (get overcare-failure-rate current-analysis) u10)
          (get overcare-failure-rate current-analysis)
        )
      }
    )
  )
)

;; Update owner care pattern tracking
(define-private (update-owner-patterns (owner principal) (is-new-plant bool))
  (let (
    (current-patterns (default-to 
      { total-succulents: u0, successful-survivals: u0, overwatering-failures: u0, underwatering-failures: u0, sunlight-failures: u0, overcare-tendency: u50, learning-curve-score: u1 }
      (map-get? owner-care-patterns { owner: owner })
    ))
  )
    (map-set owner-care-patterns
      { owner: owner }
      (if is-new-plant
        (merge current-patterns {
          total-succulents: (+ (get total-succulents current-patterns) u1)
        })
        current-patterns
      )
    )
  )
)

;; Read-only functions

;; Get succulent profile information
(define-read-only (get-succulent-profile (succulent-id uint))
  (map-get? succulent-profiles { succulent-id: succulent-id })
)

;; Get care deviation record for specific date
(define-read-only (get-care-deviation-record (succulent-id uint) (date uint))
  (map-get? care-routine-deviations { succulent-id: succulent-id, date: date })
)

;; Get environmental conditions for specific date
(define-read-only (get-environmental-conditions (succulent-id uint) (date uint))
  (map-get? environmental-conditions { succulent-id: succulent-id, date: date })
)

;; Get species failure pattern analysis
(define-read-only (get-species-analysis (species (string-ascii 50)))
  (map-get? failure-pattern-analysis { species: species })
)

;; Get owner care patterns
(define-read-only (get-owner-care-patterns (owner principal))
  (map-get? owner-care-patterns { owner: owner })
)

;; Calculate overcare probability for an owner
(define-read-only (calculate-overcare-probability (owner principal))
  (let (
    (owner-patterns (unwrap! (map-get? owner-care-patterns { owner: owner }) ERR_INSUFFICIENT_DATA))
  )
    (ok (get overcare-tendency owner-patterns))
  )
)

;; Get global statistics
(define-read-only (get-global-failure-stats)
  {
    total-failure-records: (var-get total-failure-records),
    global-overcare-rate: (var-get global-overcare-rate),
    next-succulent-id: (var-get next-succulent-id)
  }
)
