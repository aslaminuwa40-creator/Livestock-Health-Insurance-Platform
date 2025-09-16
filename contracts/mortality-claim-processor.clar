;; title: mortality-claim-processor
;; version: 1.0.0
;; summary: Automated mortality claim processing for livestock insurance
;; description: Automated claim processing for livestock mortality due to disease or extreme weather

;; Error constants
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-params (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-insufficient-funds (err u205))
(define-constant err-policy-expired (err u206))
(define-constant err-claim-already-processed (err u207))
(define-constant err-invalid-cause-of-death (err u208))
(define-constant err-policy-not-active (err u209))

;; Contract data variables
(define-data-var contract-owner principal tx-sender)
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var total-policies-created uint u0)
(define-data-var total-claims-processed uint u0)
(define-data-var total-payouts-made uint u0)
(define-data-var insurance-pool uint u0)

;; Insurance policy definitions
(define-map insurance-policies
  { policy-id: uint }
  {
    animal-id: (string-ascii 64),
    policy-holder: principal,
    coverage-amount: uint,
    premium-amount: uint,
    policy-start-height: uint,
    policy-end-height: uint,
    active: bool,
    species: (string-ascii 32),
    age-at-policy: uint,
    weight-at-policy: uint,
    risk-factors: (list 5 (string-ascii 32))
  }
)

;; Mortality claims tracking
(define-map mortality-claims
  { claim-id: uint }
  {
    policy-id: uint,
    animal-id: (string-ascii 64),
    claimant: principal,
    cause-of-death: (string-ascii 64),
    death-timestamp: uint,
    claim-timestamp: uint,
    verified: bool,
    payout-amount: uint,
    processed: bool,
    evidence-hash: (string-ascii 64),
    weather-related: bool,
    disease-related: bool
  }
)

;; Weather event data for claims validation
(define-map weather-events
  { event-id: uint }
  {
    event-type: (string-ascii 32),
    location-lat: int,
    location-lon: int,
    severity-level: uint,
    start-timestamp: uint,
    end-timestamp: uint,
    affected-radius-km: uint,
    reported-by: principal
  }
)

;; Premium calculation factors
(define-map risk-assessment-factors
  { species: (string-ascii 32) }
  {
    base-premium-rate: uint,
    age-multiplier: uint,
    disease-susceptibility: uint,
    weather-vulnerability: uint
  }
)

;; Fraud detection flags
(define-map fraud-indicators
  { claim-id: uint }
  {
    multiple-claims: bool,
    suspicious-timing: bool,
    inconsistent-evidence: bool,
    risk-score: uint,
    requires-investigation: bool
  }
)

;; Policy beneficiaries for complex policies
(define-map policy-beneficiaries
  { policy-id: uint }
  {
    primary-beneficiary: principal,
    secondary-beneficiary: (optional principal),
    payout-percentage-split: uint
  }
)

;; Create new insurance policy
(define-public (create-policy (animal-id (string-ascii 64)) (coverage-amount uint) (policy-duration-blocks uint) (species (string-ascii 32)) (age uint) (weight uint))
  (let
    (
      (policy-id (var-get next-policy-id))
      (premium (calculate-premium coverage-amount species age weight))
      (policy-end (+ stacks-block-height policy-duration-blocks))
    )
    (asserts! (> coverage-amount u0) err-invalid-params)
    (asserts! (> policy-duration-blocks u0) err-invalid-params)
    (asserts! (> age u0) err-invalid-params)
    (asserts! (> weight u0) err-invalid-params)
    
    ;; Transfer premium to contract
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    ;; Create policy
    (map-set insurance-policies { policy-id: policy-id }
      {
        animal-id: animal-id,
        policy-holder: tx-sender,
        coverage-amount: coverage-amount,
        premium-amount: premium,
        policy-start-height: stacks-block-height,
        policy-end-height: policy-end,
        active: true,
        species: species,
        age-at-policy: age,
        weight-at-policy: weight,
        risk-factors: (list)
      }
    )
    
    ;; Add premium to insurance pool
    (var-set insurance-pool (+ (var-get insurance-pool) premium))
    (var-set total-policies-created (+ (var-get total-policies-created) u1))
    (var-set next-policy-id (+ policy-id u1))
    
    (ok policy-id)
  )
)

;; Report animal mortality for insurance claim
(define-public (report-mortality (policy-id uint) (cause-of-death (string-ascii 64)) (death-timestamp uint) (evidence-hash (string-ascii 64)))
  (let
    (
      (policy (unwrap! (map-get? insurance-policies { policy-id: policy-id }) err-not-found))
      (claim-id (var-get next-claim-id))
      (is-weather-related (is-weather-caused-death cause-of-death))
      (is-disease-related (is-disease-caused-death cause-of-death))
    )
    (asserts! (is-eq tx-sender (get policy-holder policy)) err-unauthorized)
    (asserts! (get active policy) err-policy-not-active)
    (asserts! (<= stacks-block-height (get policy-end-height policy)) err-policy-expired)
    (asserts! (>= death-timestamp (get policy-start-height policy)) err-invalid-params)
    (asserts! (<= death-timestamp stacks-block-height) err-invalid-params)
    
    ;; Create mortality claim
    (map-set mortality-claims { claim-id: claim-id }
      {
        policy-id: policy-id,
        animal-id: (get animal-id policy),
        claimant: tx-sender,
        cause-of-death: cause-of-death,
        death-timestamp: death-timestamp,
        claim-timestamp: stacks-block-height,
        verified: false,
        payout-amount: u0,
        processed: false,
        evidence-hash: evidence-hash,
        weather-related: is-weather-related,
        disease-related: is-disease-related
      }
    )
    
    ;; Run fraud detection and finalize
    (begin
      (run-fraud-detection claim-id policy-id)
      (var-set next-claim-id (+ claim-id u1))
      (ok claim-id)
    )
  )
)

;; Process mortality claim automatically
(define-public (process-claim (claim-id uint))
  (let
    (
      (claim (unwrap! (map-get? mortality-claims { claim-id: claim-id }) err-not-found))
      (policy (unwrap! (map-get? insurance-policies { policy-id: (get policy-id claim) }) err-not-found))
      (fraud-check (map-get? fraud-indicators { claim-id: claim-id }))
    )
    (asserts! (not (get processed claim)) err-claim-already-processed)
    (asserts! (get active policy) err-policy-not-active)
    
    ;; Check if fraud investigation is required
    (if (and (is-some fraud-check) (get requires-investigation (unwrap-panic fraud-check)))
      ;; Manual review required
      (begin
        (map-set mortality-claims { claim-id: claim-id }
          (merge claim { verified: false, processed: false })
        )
        (ok u0) ;; Return 0 indicating manual review needed
      )
      ;; Automatic processing
      (let
        (
          (payout-amount (calculate-payout claim policy))
        )
        (asserts! (>= (var-get insurance-pool) payout-amount) err-insufficient-funds)
        
        ;; Process payout
        (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim))))
        
        ;; Update claim status
        (map-set mortality-claims { claim-id: claim-id }
          (merge claim { verified: true, processed: true, payout-amount: payout-amount })
        )
        
        ;; Update policy status
        (map-set insurance-policies { policy-id: (get policy-id claim) }
          (merge policy { active: false })
        )
        
        ;; Update contract statistics
        (var-set insurance-pool (- (var-get insurance-pool) payout-amount))
        (var-set total-claims-processed (+ (var-get total-claims-processed) u1))
        (var-set total-payouts-made (+ (var-get total-payouts-made) payout-amount))
        
        (ok payout-amount)
      )
    )
  )
)

;; Report weather event for claim validation
(define-public (report-weather-event (event-type (string-ascii 32)) (location-lat int) (location-lon int) (severity-level uint) (start-timestamp uint) (end-timestamp uint) (affected-radius-km uint))
  (let
    (
      (event-id (var-get next-claim-id))
    )
    (asserts! (> severity-level u0) err-invalid-params)
    (asserts! (> affected-radius-km u0) err-invalid-params)
    (asserts! (< start-timestamp end-timestamp) err-invalid-params)
    
    (map-set weather-events { event-id: event-id }
      {
        event-type: event-type,
        location-lat: location-lat,
        location-lon: location-lon,
        severity-level: severity-level,
        start-timestamp: start-timestamp,
        end-timestamp: end-timestamp,
        affected-radius-km: affected-radius-km,
        reported-by: tx-sender
      }
    )
    
    (ok event-id)
  )
)

;; Add funds to insurance pool (owner only)
(define-public (add-to-insurance-pool (amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) amount))
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-policy-info (policy-id uint))
  (map-get? insurance-policies { policy-id: policy-id })
)

(define-read-only (get-claim-info (claim-id uint))
  (map-get? mortality-claims { claim-id: claim-id })
)

(define-read-only (get-weather-event (event-id uint))
  (map-get? weather-events { event-id: event-id })
)

(define-read-only (get-fraud-indicators (claim-id uint))
  (map-get? fraud-indicators { claim-id: claim-id })
)

(define-read-only (get-insurance-pool-balance)
  (var-get insurance-pool)
)

(define-read-only (get-contract-statistics)
  {
    total-policies: (var-get total-policies-created),
    total-claims: (var-get total-claims-processed),
    total-payouts: (var-get total-payouts-made),
    pool-balance: (var-get insurance-pool)
  }
)

;; Verify cause of death against external data
(define-read-only (verify-cause-of-death (claim-id uint) (animal-id (string-ascii 64)))
  (let
    (
      (claim (map-get? mortality-claims { claim-id: claim-id }))
    )
    (match claim
      claim-data
      (let
        (
          (cause (get cause-of-death claim-data))
          (is-valid (or 
            (get weather-related claim-data)
            (get disease-related claim-data)
            (is-eq cause "accident")
            (is-eq cause "predation")
          ))
        )
        (ok is-valid)
      )
      (ok false)
    )
  )
)

;; Calculate premium based on risk factors
(define-read-only (calculate-premium-quote (coverage-amount uint) (species (string-ascii 32)) (age uint) (weight uint))
  (calculate-premium coverage-amount species age weight)
)

;; Private helper functions
(define-private (calculate-premium (coverage-amount uint) (species (string-ascii 32)) (age uint) (weight uint))
  (let
    (
      (base-rate u50) ;; Base rate per 1000 STX coverage
      (age-factor (if (> age u5) u20 u10))
      (species-factor (if (is-eq species "cattle") u15 u10))
      (coverage-factor (/ coverage-amount u1000000)) ;; 1 STX = 1,000,000 micro-STX
    )
    (+ (* base-rate coverage-factor) age-factor species-factor)
  )
)

(define-private (calculate-payout (claim (tuple { policy-id: uint, animal-id: (string-ascii 64), claimant: principal, cause-of-death: (string-ascii 64), death-timestamp: uint, claim-timestamp: uint, verified: bool, payout-amount: uint, processed: bool, evidence-hash: (string-ascii 64), weather-related: bool, disease-related: bool })) (policy (tuple { animal-id: (string-ascii 64), policy-holder: principal, coverage-amount: uint, premium-amount: uint, policy-start-height: uint, policy-end-height: uint, active: bool, species: (string-ascii 32), age-at-policy: uint, weight-at-policy: uint, risk-factors: (list 5 (string-ascii 32)) })))
  (let
    (
      (base-coverage (get coverage-amount policy))
      (age-at-death (+ (get age-at-policy policy) (/ (- (get death-timestamp claim) (get policy-start-height policy)) u52560))) ;; Approximate blocks per year
      (depreciation-factor (if (> age-at-death u8) u80 u100)) ;; 20% depreciation after 8 years
    )
    (/ (* base-coverage depreciation-factor) u100)
  )
)

(define-private (is-weather-caused-death (cause (string-ascii 64)))
  (or
    (is-eq cause "flood")
    (is-eq cause "drought")
    (is-eq cause "hurricane")
    (is-eq cause "tornado")
    (is-eq cause "extreme-cold")
    (is-eq cause "extreme-heat")
    (is-eq cause "lightning")
  )
)

(define-private (is-disease-caused-death (cause (string-ascii 64)))
  (or
    (is-eq cause "foot-and-mouth")
    (is-eq cause "mad-cow-disease")
    (is-eq cause "avian-influenza")
    (is-eq cause "swine-fever")
    (is-eq cause "anthrax")
    (is-eq cause "tuberculosis")
    (is-eq cause "brucellosis")
  )
)

(define-private (run-fraud-detection (claim-id uint) (policy-id uint))
  (let
    (
      (claim (unwrap-panic (map-get? mortality-claims { claim-id: claim-id })))
      (policy (unwrap-panic (map-get? insurance-policies { policy-id: policy-id })))
      (claim-timing (- (get claim-timestamp claim) (get death-timestamp claim)))
      (policy-timing (- (get death-timestamp claim) (get policy-start-height policy)))
    )
    ;; Check for suspicious patterns
    (let
      (
        (suspicious-timing (< policy-timing u144)) ;; Claimed within 24 hours of policy start
        (late-reporting (> claim-timing u1008)) ;; Reported more than a week after death
        (risk-score (+ (if suspicious-timing u30 u0) (if late-reporting u20 u0)))
        (requires-investigation (> risk-score u25))
      )
      (map-set fraud-indicators { claim-id: claim-id }
        {
          multiple-claims: false, ;; Could be enhanced to check for multiple claims
          suspicious-timing: suspicious-timing,
          inconsistent-evidence: false, ;; Could be enhanced with external verification
          risk-score: risk-score,
          requires-investigation: requires-investigation
        }
      )
    )
    true
  )
)

