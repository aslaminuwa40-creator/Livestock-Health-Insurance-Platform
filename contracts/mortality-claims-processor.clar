;; title: mortality-claims-processor
;; version: 1.0.0
;; summary: Automated claim processing for livestock mortality based on health metrics and outbreak data
;; description: This contract handles the automated processing of mortality claims using
;;              health data and outbreak information to validate and process payouts.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_POLICY_NOT_FOUND (err u301))
(define-constant ERR_CLAIM_NOT_FOUND (err u302))
(define-constant ERR_INVALID_CLAIM_DATA (err u303))
(define-constant ERR_POLICY_EXPIRED (err u304))
(define-constant ERR_POLICY_INACTIVE (err u305))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u306))
(define-constant ERR_INSUFFICIENT_FUNDS (err u307))
(define-constant ERR_INVALID_PREMIUM (err u308))
(define-constant ERR_ANIMAL_NOT_COVERED (err u309))

;; Claim status constants
(define-constant CLAIM_PENDING u0)
(define-constant CLAIM_APPROVED u1)
(define-constant CLAIM_REJECTED u2)
(define-constant CLAIM_PAID u3)

;; Policy status constants
(define-constant POLICY_ACTIVE u1)
(define-constant POLICY_EXPIRED u2)
(define-constant POLICY_CANCELLED u3)
(define-constant POLICY_SUSPENDED u4)

;; Coverage types
(define-constant COVERAGE_BASIC u1)
(define-constant COVERAGE_STANDARD u2)
(define-constant COVERAGE_PREMIUM u3)
(define-constant COVERAGE_COMPREHENSIVE u4)

;; Data Variables
(define-data-var total-policies uint u0)
(define-data-var total-claims uint u0)
(define-data-var total-payouts uint u0)
(define-data-var total-premiums-collected uint u0)
(define-data-var contract-balance uint u0)
(define-data-var minimum-premium uint u50000)
(define-data-var maximum-coverage uint u10000000)

;; Policy management
(define-map insurance-policies
  { policy-id: uint }
  {
    policy-holder: principal,
    animal-id: (string-ascii 50),
    coverage-amount: uint,
    premium-amount: uint,
    coverage-type: uint,
    policy-start-block: uint,
    policy-end-block: uint,
    policy-status: uint,
    last-premium-payment: uint,
    total-premiums-paid: uint,
    claim-history-count: uint
  }
)

;; Claims tracking
(define-map mortality-claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    animal-id: (string-ascii 50),
    death-timestamp: uint,
    reported-timestamp: uint,
    cause-of-death: (string-ascii 100),
    health-data-reference: uint,
    outbreak-data-reference: uint,
    claim-amount: uint,
    claim-status: uint,
    verification-score: uint,
    processing-notes: (string-ascii 300)
  }
)

;; Premium payment tracking
(define-map premium-payments
  { policy-id: uint, payment-timestamp: uint }
  {
    amount-paid: uint,
    payment-method: (string-ascii 30),
    payment-block: uint,
    late-fee: uint,
    total-amount: uint
  }
)

;; Payout records
(define-map claim-payouts
  { claim-id: uint }
  {
    payout-amount: uint,
    processing-fee: uint,
    net-payout: uint,
    payout-timestamp: uint,
    payout-method: (string-ascii 30),
    verification-details: (string-ascii 300)
  }
)

;; Risk assessment data
(define-map risk-assessments
  { animal-id: (string-ascii 50) }
  {
    base-risk-score: uint,
    health-risk-factor: uint,
    location-risk-factor: uint,
    breed-risk-factor: uint,
    age-risk-factor: uint,
    combined-risk-score: uint,
    last-assessment: uint
  }
)

;; Policy counters
(define-data-var policy-counter uint u0)
(define-data-var claim-counter uint u0)

;; Public Functions

;; Create new insurance policy
(define-public (create-policy
  (animal-id (string-ascii 50))
  (coverage-amount uint)
  (coverage-type uint)
  (policy-duration-blocks uint)
)
  (let (
    (policy-id (+ (var-get policy-counter) u1))
    (premium-amount (calculate-premium coverage-amount coverage-type animal-id))
    (policy-start stacks-block-height)
    (policy-end (+ stacks-block-height policy-duration-blocks))
  )
    ;; Validate inputs
    (asserts! (and (>= coverage-type u1) (<= coverage-type u4)) ERR_INVALID_CLAIM_DATA)
    (asserts! (and (>= coverage-amount (var-get minimum-premium)) (<= coverage-amount (var-get maximum-coverage))) ERR_INVALID_PREMIUM)
    (asserts! (> policy-duration-blocks u1000) ERR_INVALID_CLAIM_DATA) ;; Minimum 1000 blocks duration
    
    ;; Create the policy
    (map-set insurance-policies
      { policy-id: policy-id }
      {
        policy-holder: tx-sender,
        animal-id: animal-id,
        coverage-amount: coverage-amount,
        premium-amount: premium-amount,
        coverage-type: coverage-type,
        policy-start-block: policy-start,
        policy-end-block: policy-end,
        policy-status: POLICY_ACTIVE,
        last-premium-payment: stacks-block-height,
        total-premiums-paid: u0,
        claim-history-count: u0
      }
    )
    
    ;; Initialize risk assessment
    (try! (calculate-initial-risk-assessment animal-id coverage-type))
    
    ;; Update counters
    (var-set policy-counter policy-id)
    (var-set total-policies (+ (var-get total-policies) u1))
    
    (ok { policy-id: policy-id, premium-amount: premium-amount, status: "created" })
  )
)

;; Collect premium payment
(define-public (collect-premium
  (policy-id uint)
  (payment-amount uint)
)
  (let (
    (policy-info (unwrap! (map-get? insurance-policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
    (expected-premium (get premium-amount policy-info))
    (current-block stacks-block-height)
  )
    ;; Validate policy is active
    (asserts! (is-eq (get policy-status policy-info) POLICY_ACTIVE) ERR_POLICY_INACTIVE)
    ;; Validate payment amount
    (asserts! (>= payment-amount expected-premium) ERR_INVALID_PREMIUM)
    ;; Verify policy holder
    (asserts! (is-eq tx-sender (get policy-holder policy-info)) ERR_UNAUTHORIZED)
    
    ;; Record premium payment
    (map-set premium-payments
      { policy-id: policy-id, payment-timestamp: current-block }
      {
        amount-paid: payment-amount,
        payment-method: "blockchain",
        payment-block: current-block,
        late-fee: u0,
        total-amount: payment-amount
      }
    )
    
    ;; Update policy with payment info
    (map-set insurance-policies
      { policy-id: policy-id }
      (merge policy-info {
        last-premium-payment: current-block,
        total-premiums-paid: (+ (get total-premiums-paid policy-info) payment-amount)
      })
    )
    
    ;; Update contract balance and totals
    (var-set contract-balance (+ (var-get contract-balance) payment-amount))
    (var-set total-premiums-collected (+ (var-get total-premiums-collected) payment-amount))
    
    (ok { policy-id: policy-id, amount-paid: payment-amount, status: "premium-collected" })
  )
)

;; Report animal mortality for claim processing
(define-public (report-mortality
  (policy-id uint)
  (animal-id (string-ascii 50))
  (cause-of-death (string-ascii 100))
  (death-timestamp uint)
)
  (let (
    (policy-info (unwrap! (map-get? insurance-policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
    (claim-id (+ (var-get claim-counter) u1))
    (current-block stacks-block-height)
  )
    ;; Validate policy and animal match
    (asserts! (is-eq (get animal-id policy-info) animal-id) ERR_ANIMAL_NOT_COVERED)
    ;; Validate policy is active and not expired
    (asserts! (is-eq (get policy-status policy-info) POLICY_ACTIVE) ERR_POLICY_INACTIVE)
    (asserts! (<= current-block (get policy-end-block policy-info)) ERR_POLICY_EXPIRED)
    ;; Verify policy holder
    (asserts! (is-eq tx-sender (get policy-holder policy-info)) ERR_UNAUTHORIZED)
    ;; Validate death timestamp
    (asserts! (and (>= death-timestamp (get policy-start-block policy-info)) (<= death-timestamp current-block)) ERR_INVALID_CLAIM_DATA)
    
    ;; Create mortality claim
    (map-set mortality-claims
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        claimant: tx-sender,
        animal-id: animal-id,
        death-timestamp: death-timestamp,
        reported-timestamp: current-block,
        cause-of-death: cause-of-death,
        health-data-reference: u0,
        outbreak-data-reference: u0,
        claim-amount: (get coverage-amount policy-info),
        claim-status: CLAIM_PENDING,
        verification-score: u0,
        processing-notes: "Claim submitted, pending verification"
      }
    )
    
    ;; Update policy claim history
    (map-set insurance-policies
      { policy-id: policy-id }
      (merge policy-info {
        claim-history-count: (+ (get claim-history-count policy-info) u1)
      })
    )
    
    ;; Update counters
    (var-set claim-counter claim-id)
    (var-set total-claims (+ (var-get total-claims) u1))
    
    ;; Auto-process the claim
    (try! (process-claim claim-id))
    
    (ok { claim-id: claim-id, status: "reported" })
  )
)

;; Process mortality claim with automated validation
(define-public (process-claim (claim-id uint))
  (let (
    (claim-info (unwrap! (map-get? mortality-claims { claim-id: claim-id }) ERR_CLAIM_NOT_FOUND))
    (policy-info (unwrap! (map-get? insurance-policies { policy-id: (get policy-id claim-info) }) ERR_POLICY_NOT_FOUND))
    (verification-result (verify-mortality-claim claim-id))
  )
    ;; Check if claim is still pending
    (asserts! (is-eq (get claim-status claim-info) CLAIM_PENDING) ERR_CLAIM_ALREADY_PROCESSED)
    
    (let (
      (verification-score (unwrap! verification-result ERR_INVALID_CLAIM_DATA))
      (claim-approved (>= verification-score u70)) ;; 70% threshold for approval
      (new-status (if claim-approved CLAIM_APPROVED CLAIM_REJECTED))
      (processing-notes (if claim-approved "Claim approved - verification passed" "Claim rejected - insufficient verification"))
    )
      ;; Update claim status
      (map-set mortality-claims
        { claim-id: claim-id }
        (merge claim-info {
          claim-status: new-status,
          verification-score: verification-score,
          processing-notes: processing-notes
        })
      )
      
      ;; Process payout if approved
      (if claim-approved
        (try! (process-payout claim-id (get claim-amount claim-info)))
        (ok u0)
      )
      
      (ok { claim-id: claim-id, approved: claim-approved, verification-score: verification-score })
    )
  )
)

;; Process approved claim payout
(define-public (process-payout
  (claim-id uint)
  (payout-amount uint)
)
  (let (
    (claim-info (unwrap! (map-get? mortality-claims { claim-id: claim-id }) ERR_CLAIM_NOT_FOUND))
    (processing-fee (/ (* payout-amount u5) u100)) ;; 5% processing fee
    (net-payout (- payout-amount processing-fee))
    (current-balance (var-get contract-balance))
  )
    ;; Verify claim is approved
    (asserts! (is-eq (get claim-status claim-info) CLAIM_APPROVED) ERR_CLAIM_ALREADY_PROCESSED)
    ;; Check sufficient contract balance
    (asserts! (>= current-balance net-payout) ERR_INSUFFICIENT_FUNDS)
    
    ;; Record payout
    (map-set claim-payouts
      { claim-id: claim-id }
      {
        payout-amount: payout-amount,
        processing-fee: processing-fee,
        net-payout: net-payout,
        payout-timestamp: stacks-block-height,
        payout-method: "automated",
        verification-details: "Mortality verified through health and outbreak data correlation"
      }
    )
    
    ;; Update claim status to paid
    (map-set mortality-claims
      { claim-id: claim-id }
      (merge claim-info { claim-status: CLAIM_PAID })
    )
    
    ;; Update contract financials
    (var-set contract-balance (- current-balance net-payout))
    (var-set total-payouts (+ (var-get total-payouts) net-payout))
    
    (ok { claim-id: claim-id, net-payout: net-payout, status: "paid" })
  )
)

;; Calculate premium based on risk factors
(define-public (calculate-premium
  (coverage-amount uint)
  (coverage-type uint)
  (animal-id (string-ascii 50))
)
  (let (
    (base-rate (if (is-eq coverage-type u4) u8 ;; Comprehensive: 8%
                (if (is-eq coverage-type u3) u6 ;; Premium: 6%
                 (if (is-eq coverage-type u2) u4 ;; Standard: 4%
                  u2)))) ;; Basic: 2%
    (risk-data (default-to { combined-risk-score: u50 } (map-get? risk-assessments { animal-id: animal-id })))
    (risk-multiplier (+ u100 (/ (get combined-risk-score risk-data) u2))) ;; Risk adds 0-50% to premium
    (base-premium (/ (* coverage-amount base-rate) u100))
    (adjusted-premium (/ (* base-premium risk-multiplier) u100))
  )
    (if (< adjusted-premium (var-get minimum-premium)) (var-get minimum-premium) adjusted-premium)
  )
)

;; Calculate initial risk assessment for an animal
(define-public (calculate-initial-risk-assessment
  (animal-id (string-ascii 50))
  (coverage-type uint)
)
  (let (
    ;; Base risk factors (simplified for demonstration)
    (base-risk u30)
    (health-risk u20) ;; Would integrate with animal-health-monitor
    (location-risk u25) ;; Would integrate with disease-outbreak-oracle
    (breed-risk u15)
    (age-risk u20)
    (combined-risk (/ (+ base-risk health-risk location-risk breed-risk age-risk) u5))
  )
    (map-set risk-assessments
      { animal-id: animal-id }
      {
        base-risk-score: base-risk,
        health-risk-factor: health-risk,
        location-risk-factor: location-risk,
        breed-risk-factor: breed-risk,
        age-risk-factor: age-risk,
        combined-risk-score: combined-risk,
        last-assessment: stacks-block-height
      }
    )
    
    (ok combined-risk)
  )
)

;; Read-only Functions

;; Get policy information
(define-read-only (get-policy-info (policy-id uint))
  (map-get? insurance-policies { policy-id: policy-id })
)

;; Get claim information
(define-read-only (get-claim-info (claim-id uint))
  (map-get? mortality-claims { claim-id: claim-id })
)

;; Get payout information
(define-read-only (get-payout-info (claim-id uint))
  (map-get? claim-payouts { claim-id: claim-id })
)

;; Get risk assessment
(define-read-only (get-risk-assessment (animal-id (string-ascii 50)))
  (map-get? risk-assessments { animal-id: animal-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-policies: (var-get total-policies),
    total-claims: (var-get total-claims),
    total-payouts: (var-get total-payouts),
    total-premiums-collected: (var-get total-premiums-collected),
    contract-balance: (var-get contract-balance),
    minimum-premium: (var-get minimum-premium),
    maximum-coverage: (var-get maximum-coverage)
  }
)

;; Private Functions

;; Verify mortality claim using available data from other contracts
(define-private (verify-mortality-claim (claim-id uint))
  (let (
    (claim-info (unwrap! (map-get? mortality-claims { claim-id: claim-id }) (err u0)))
    (animal-id (get animal-id claim-info))
    (death-timestamp (get death-timestamp claim-info))
    (cause-of-death (get cause-of-death claim-info))
    
    ;; Get health data verification score
    (health-data-score (get-health-verification-score animal-id death-timestamp))
    ;; Get outbreak data verification score
    (outbreak-data-score (get-outbreak-verification-score animal-id death-timestamp cause-of-death))
    ;; Verify timing consistency
    (timing-score (verify-timing-consistency claim-id death-timestamp))
    ;; Verify documentation completeness
    (documentation-score (verify-documentation-completeness claim-info))
    
    (combined-score (/ (+ health-data-score outbreak-data-score timing-score documentation-score) u4))
  )
    (ok combined-score)
  )
)

;; Get health verification score by querying animal-health-monitor contract
(define-private (get-health-verification-score (animal-id (string-ascii 50)) (death-timestamp uint))
  (let (
    ;; Try to get animal health status from health monitor contract
    ;; Note: In a real implementation, this would use contract-call?
    ;; For now, we simulate the verification logic
    (health-status (get-simulated-health-status animal-id death-timestamp))
    (health-trend-score (get health-trend health-status))
    (vital-signs-score (get vital-signs health-status))
  )
    ;; Calculate health-based verification score
    (if (< health-trend-score u40)
      u90 ;; High confidence if health was declining
      (if (< health-trend-score u60)
        u70 ;; Medium confidence
        u50 ;; Lower confidence if animal was healthy
      )
    )
  )
)

;; Get outbreak verification score by checking disease patterns
(define-private (get-outbreak-verification-score 
  (animal-id (string-ascii 50)) 
  (death-timestamp uint) 
  (cause-of-death (string-ascii 100))
)
  (let (
    ;; Simulate checking for regional outbreaks
    ;; In real implementation, this would query disease-outbreak-oracle
    (regional-outbreak-risk (get-simulated-regional-risk animal-id death-timestamp))
    (cause-correlation (verify-cause-correlation cause-of-death regional-outbreak-risk))
  )
    (if (and (> regional-outbreak-risk u50) (> cause-correlation u70))
      u95 ;; Very high confidence if death correlates with known outbreak
      (if (> regional-outbreak-risk u30)
        u75 ;; High confidence if moderate outbreak risk
        u60 ;; Moderate confidence otherwise
      )
    )
  )
)

;; Simulate health status retrieval (in real implementation, would use contract-call?)
(define-private (get-simulated-health-status (animal-id (string-ascii 50)) (death-timestamp uint))
  ;; Simulate health status with trend and vital signs
  { health-trend: u35, vital-signs: u45, last-updated: death-timestamp }
)

;; Simulate regional risk assessment (in real implementation, would use contract-call?)
(define-private (get-simulated-regional-risk (animal-id (string-ascii 50)) (death-timestamp uint))
  ;; Simulate moderate regional outbreak risk
  u60
)

;; Verify timing consistency of the claim
(define-private (verify-timing-consistency (claim-id uint) (death-timestamp uint))
  (let (
    (claim-info (unwrap! (map-get? mortality-claims { claim-id: claim-id }) u0))
    (reported-timestamp (get reported-timestamp claim-info))
    (time-gap (- reported-timestamp death-timestamp))
  )
    ;; Higher score for quicker reporting (within reasonable bounds)
    (if (< time-gap u1000) ;; Reported within 1000 blocks (~1 week)
      u95
      (if (< time-gap u2000) ;; Within 2000 blocks (~2 weeks)
        u80
        u60
      )
    )
  )
)

;; Verify documentation completeness
(define-private (verify-documentation-completeness (claim-info { policy-id: uint, claimant: principal, animal-id: (string-ascii 50), death-timestamp: uint, reported-timestamp: uint, cause-of-death: (string-ascii 100), health-data-reference: uint, outbreak-data-reference: uint, claim-amount: uint, claim-status: uint, verification-score: uint, processing-notes: (string-ascii 300) }))
  (let (
    (has-cause (> (len (get cause-of-death claim-info)) u0))
    (has-valid-timestamp (> (get death-timestamp claim-info) u0))
    (has-valid-amount (> (get claim-amount claim-info) u0))
  )
    ;; Score based on documentation completeness
    (if (and has-cause has-valid-timestamp has-valid-amount)
      u90
      u60
    )
  )
)

;; Verify correlation between cause of death and outbreak data
(define-private (verify-cause-correlation (cause-of-death (string-ascii 100)) (outbreak-risk uint))
  ;; Higher correlation score for disease-related deaths during high outbreak risk
  (if (is-eq cause-of-death "disease")
    (if (> outbreak-risk u70)
      u90 ;; High correlation
      u70 ;; Moderate correlation
    )
    (if (is-eq cause-of-death "accident")
      u60 ;; Independent of outbreaks
      u50 ;; Other causes
    )
  )
)

;; Calculate cause-of-death verification score
(define-private (verify-cause-of-death
  (cause-of-death (string-ascii 100))
  (animal-id (string-ascii 50))
  (death-timestamp uint)
)
  ;; Simplified verification logic
  (if (is-eq cause-of-death "disease")
    u85 ;; High confidence for disease-related deaths
    (if (is-eq cause-of-death "accident")
      u70 ;; Medium confidence for accidents
      u60 ;; Lower confidence for other causes
    )
  )
)

