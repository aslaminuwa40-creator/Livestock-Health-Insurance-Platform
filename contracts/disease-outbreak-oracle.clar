;; title: disease-outbreak-oracle
;; version: 1.0.0
;; summary: Integration with veterinary databases and government health alerts for disease tracking
;; description: This contract serves as a trusted oracle for disease outbreak information,
;;              integrating with external health databases and government alerts.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_OUTBREAK_DATA (err u201))
(define-constant ERR_OUTBREAK_NOT_FOUND (err u202))
(define-constant ERR_INVALID_DATA_SOURCE (err u203))
(define-constant ERR_DATA_SOURCE_EXISTS (err u204))
(define-constant ERR_INVALID_LOCATION (err u205))
(define-constant ERR_INVALID_SEVERITY (err u206))

;; Disease severity levels
(define-constant SEVERITY_LOW u1)
(define-constant SEVERITY_MODERATE u2)
(define-constant SEVERITY_HIGH u3)
(define-constant SEVERITY_CRITICAL u4)

;; Risk levels
(define-constant RISK_MINIMAL u10)
(define-constant RISK_LOW u30)
(define-constant RISK_MODERATE u50)
(define-constant RISK_HIGH u70)
(define-constant RISK_EXTREME u90)

;; Data Variables
(define-data-var total-outbreaks uint u0)
(define-data-var active-outbreaks uint u0)
(define-data-var total-data-sources uint u0)
(define-data-var last-update-block uint u0)
(define-data-var oracle-active bool true)

;; Authorized data sources registry
(define-map data-sources
  { source-id: (string-ascii 50) }
  {
    source-name: (string-ascii 100),
    source-type: (string-ascii 30),
    authority-level: uint,
    contact-info: (string-ascii 200),
    registration-block: uint,
    last-update-block: uint,
    is-active: bool,
    total-reports: uint
  }
)

;; Disease outbreak tracking
(define-map disease-outbreaks
  { outbreak-id: uint }
  {
    disease-name: (string-ascii 50),
    location-region: (string-ascii 50),
    location-coordinates: { x: uint, y: uint },
    severity-level: uint,
    affected-species: (string-ascii 100),
    confirmed-cases: uint,
    suspected-cases: uint,
    fatality-rate: uint,
    transmission-rate: uint,
    first-reported-block: uint,
    last-updated-block: uint,
    reporting-source: (string-ascii 50),
    containment-status: (string-ascii 30),
    is-active: bool
  }
)

;; Risk assessment mapping by location
(define-map location-risk-levels
  { region: (string-ascii 50) }
  {
    current-risk-level: uint,
    active-diseases: (list 10 (string-ascii 50)),
    total-outbreaks: uint,
    last-assessment: uint,
    risk-factors: (string-ascii 200)
  }
)

;; Historical outbreak data
(define-map outbreak-history
  { outbreak-id: uint, update-timestamp: uint }
  {
    severity-change: int,
    case-count-change: int,
    new-regions-affected: uint,
    containment-progress: uint,
    notes: (string-ascii 300)
  }
)

;; Disease information registry
(define-map disease-database
  { disease-id: (string-ascii 50) }
  {
    disease-name: (string-ascii 50),
    disease-category: (string-ascii 30),
    affected-species: (string-ascii 100),
    symptoms: (string-ascii 300),
    transmission-method: (string-ascii 100),
    incubation-period: uint,
    mortality-rate: uint,
    treatment-available: bool,
    prevention-measures: (string-ascii 300)
  }
)

(define-data-var outbreak-counter uint u0)
(define-data-var disease-counter uint u0)

;; Public Functions

;; Register a new authorized data source
(define-public (register-data-source
  (source-id (string-ascii 50))
  (source-name (string-ascii 100))
  (source-type (string-ascii 30))
  (authority-level uint)
  (contact-info (string-ascii 200))
)
  (begin
    ;; Only contract owner can register data sources initially
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    ;; Check if source already exists
    (asserts! (is-none (map-get? data-sources { source-id: source-id })) ERR_DATA_SOURCE_EXISTS)
    ;; Validate authority level
    (asserts! (and (>= authority-level u1) (<= authority-level u5)) ERR_INVALID_DATA_SOURCE)
    
    ;; Register the data source
    (map-set data-sources
      { source-id: source-id }
      {
        source-name: source-name,
        source-type: source-type,
        authority-level: authority-level,
        contact-info: contact-info,
        registration-block: stacks-block-height,
        last-update-block: stacks-block-height,
        is-active: true,
        total-reports: u0
      }
    )
    
    ;; Update counter
    (var-set total-data-sources (+ (var-get total-data-sources) u1))
    
    (ok { source-id: source-id, status: "registered" })
  )
)

;; Report a new disease outbreak
(define-public (report-disease-outbreak
  (disease-name (string-ascii 50))
  (location-region (string-ascii 50))
  (location-x uint)
  (location-y uint)
  (severity-level uint)
  (affected-species (string-ascii 100))
  (confirmed-cases uint)
  (suspected-cases uint)
  (source-id (string-ascii 50))
)
  (let (
    (source-info (unwrap! (map-get? data-sources { source-id: source-id }) ERR_INVALID_DATA_SOURCE))
    (outbreak-id (+ (var-get outbreak-counter) u1))
    (current-block stacks-block-height)
  )
    ;; Validate reporting source is active
    (asserts! (get is-active source-info) ERR_INVALID_DATA_SOURCE)
    ;; Validate severity level
    (asserts! (and (>= severity-level u1) (<= severity-level u4)) ERR_INVALID_SEVERITY)
    ;; Validate location coordinates
    (asserts! (and (> location-x u0) (> location-y u0)) ERR_INVALID_LOCATION)
    
    ;; Calculate fatality and transmission rates based on cases
    (let (
      (total-cases (+ confirmed-cases suspected-cases))
      (estimated-fatality-rate (if (> confirmed-cases u0) (/ (* confirmed-cases u100) total-cases) u0))
      (estimated-transmission-rate (calculate-transmission-rate severity-level total-cases))
    )
      ;; Create outbreak record
      (map-set disease-outbreaks
        { outbreak-id: outbreak-id }
        {
          disease-name: disease-name,
          location-region: location-region,
          location-coordinates: { x: location-x, y: location-y },
          severity-level: severity-level,
          affected-species: affected-species,
          confirmed-cases: confirmed-cases,
          suspected-cases: suspected-cases,
          fatality-rate: estimated-fatality-rate,
          transmission-rate: estimated-transmission-rate,
          first-reported-block: current-block,
          last-updated-block: current-block,
          reporting-source: source-id,
          containment-status: "investigating",
          is-active: true
        }
      )
      
      ;; Update data source statistics
      (map-set data-sources
        { source-id: source-id }
        (merge source-info { 
          last-update-block: current-block,
          total-reports: (+ (get total-reports source-info) u1)
        })
      )
      
      ;; Update regional risk assessment
      (try! (update-regional-risk location-region disease-name severity-level))
      
      ;; Update counters
      (var-set outbreak-counter outbreak-id)
      (var-set total-outbreaks (+ (var-get total-outbreaks) u1))
      (var-set active-outbreaks (+ (var-get active-outbreaks) u1))
      (var-set last-update-block current-block)
      
      (ok { outbreak-id: outbreak-id, status: "reported" })
    )
  )
)

;; Update existing outbreak status
(define-public (update-outbreak-status
  (outbreak-id uint)
  (new-confirmed-cases uint)
  (new-suspected-cases uint)
  (new-severity uint)
  (containment-status (string-ascii 30))
  (source-id (string-ascii 50))
)
  (let (
    (outbreak-info (unwrap! (map-get? disease-outbreaks { outbreak-id: outbreak-id }) ERR_OUTBREAK_NOT_FOUND))
    (source-info (unwrap! (map-get? data-sources { source-id: source-id }) ERR_INVALID_DATA_SOURCE))
    (current-block stacks-block-height)
    (severity-change (- (to-int new-severity) (to-int (get severity-level outbreak-info))))
    (case-change (- (to-int new-confirmed-cases) (to-int (get confirmed-cases outbreak-info))))
  )
    ;; Validate source authority and active status
    (asserts! (get is-active source-info) ERR_INVALID_DATA_SOURCE)
    (asserts! (get is-active outbreak-info) ERR_OUTBREAK_NOT_FOUND)
    
    ;; Update outbreak record
    (map-set disease-outbreaks
      { outbreak-id: outbreak-id }
      (merge outbreak-info {
        confirmed-cases: new-confirmed-cases,
        suspected-cases: new-suspected-cases,
        severity-level: new-severity,
        containment-status: containment-status,
        last-updated-block: current-block,
        transmission-rate: (calculate-transmission-rate new-severity (+ new-confirmed-cases new-suspected-cases))
      })
    )
    
    ;; Record historical change
    (map-set outbreak-history
      { outbreak-id: outbreak-id, update-timestamp: current-block }
      {
        severity-change: severity-change,
        case-count-change: case-change,
        new-regions-affected: u0,
        containment-progress: (if (is-eq containment-status "contained") u100 u50),
        notes: "Outbreak status updated"
      }
    )
    
    ;; Update regional risk if severity changed significantly
    (if (>= (abs severity-change) 1)
      (try! (update-regional-risk (get location-region outbreak-info) (get disease-name outbreak-info) new-severity))
      (ok true)
    )
    
    ;; If outbreak is resolved, update active counter
    (if (is-eq containment-status "resolved")
      (var-set active-outbreaks (- (var-get active-outbreaks) u1))
      true
    )
    
    (var-set last-update-block current-block)
    (ok { outbreak-id: outbreak-id, status: "updated" })
  )
)

;; Add disease to database
(define-public (add-disease-info
  (disease-id (string-ascii 50))
  (disease-name (string-ascii 50))
  (disease-category (string-ascii 30))
  (affected-species (string-ascii 100))
  (symptoms (string-ascii 300))
  (transmission-method (string-ascii 100))
  (incubation-period uint)
  (mortality-rate uint)
  (treatment-available bool)
  (prevention-measures (string-ascii 300))
)
  (begin
    ;; Only authorized data sources can add disease info
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set disease-database
      { disease-id: disease-id }
      {
        disease-name: disease-name,
        disease-category: disease-category,
        affected-species: affected-species,
        symptoms: symptoms,
        transmission-method: transmission-method,
        incubation-period: incubation-period,
        mortality-rate: mortality-rate,
        treatment-available: treatment-available,
        prevention-measures: prevention-measures
      }
    )
    
    (var-set disease-counter (+ (var-get disease-counter) u1))
    (ok { disease-id: disease-id, status: "added" })
  )
)

;; Update regional risk assessment
(define-public (update-regional-risk
  (region (string-ascii 50))
  (disease-name (string-ascii 50))
  (severity-level uint)
)
  (let (
    (current-risk (default-to { current-risk-level: RISK_MINIMAL, active-diseases: (list), total-outbreaks: u0, last-assessment: u0, risk-factors: "" }
                                (map-get? location-risk-levels { region: region })))
    (new-risk-level (calculate-regional-risk-level severity-level (get total-outbreaks current-risk)))
    (updated-diseases (unwrap! (as-max-len? (append (get active-diseases current-risk) disease-name) u10) (ok true)))
  )
    (map-set location-risk-levels
      { region: region }
      {
        current-risk-level: new-risk-level,
        active-diseases: updated-diseases,
        total-outbreaks: (+ (get total-outbreaks current-risk) u1),
        last-assessment: stacks-block-height,
        risk-factors: "Disease outbreak reported in region"
      }
    )
    
    (ok new-risk-level)
  )
)

;; Read-only Functions

;; Get outbreak information
(define-read-only (get-outbreak-info (outbreak-id uint))
  (map-get? disease-outbreaks { outbreak-id: outbreak-id })
)

;; Get risk level for specific location
(define-read-only (get-risk-level (region (string-ascii 50)))
  (map-get? location-risk-levels { region: region })
)

;; Get data source information
(define-read-only (get-data-source-info (source-id (string-ascii 50)))
  (map-get? data-sources { source-id: source-id })
)

;; Get disease database entry
(define-read-only (get-disease-info (disease-id (string-ascii 50)))
  (map-get? disease-database { disease-id: disease-id })
)

;; Get oracle statistics
(define-read-only (get-oracle-stats)
  {
    total-outbreaks: (var-get total-outbreaks),
    active-outbreaks: (var-get active-outbreaks),
    total-data-sources: (var-get total-data-sources),
    last-update: (var-get last-update-block),
    oracle-active: (var-get oracle-active)
  }
)

;; Validate outbreak data
(define-read-only (validate-outbreak-data
  (disease-name (string-ascii 50))
  (severity-level uint)
  (case-count uint)
)
  (and 
    (> (len disease-name) u0)
    (and (>= severity-level u1) (<= severity-level u4))
    (>= case-count u1)
  )
)

;; Private Functions

;; Calculate transmission rate based on severity and cases
(define-private (calculate-transmission-rate (severity uint) (total-cases uint))
  (let (
    (base-rate (if (is-eq severity u4) u80
                (if (is-eq severity u3) u60
                 (if (is-eq severity u2) u40 u20))))
    (case-multiplier (if (> total-cases u100) u120
                     (if (> total-cases u50) u110 u100)))
  )
    (if (> (/ (* base-rate case-multiplier) u100) u100) u100 (/ (* base-rate case-multiplier) u100))
  )
)

;; Calculate regional risk level
(define-private (calculate-regional-risk-level (outbreak-severity uint) (historical-outbreaks uint))
  (let (
    (severity-weight (if (is-eq outbreak-severity u4) u40
                     (if (is-eq outbreak-severity u3) u30
                      (if (is-eq outbreak-severity u2) u20 u10))))
    (history-weight (min u30 (* historical-outbreaks u5)))
    (total-risk (+ severity-weight history-weight))
  )
    (if (>= total-risk u70) RISK_EXTREME
    (if (>= total-risk u50) RISK_HIGH
     (if (>= total-risk u30) RISK_MODERATE
      (if (>= total-risk u15) RISK_LOW RISK_MINIMAL))))
  )
)

;; Get absolute value of integer
(define-private (abs (value int))
  (if (>= value 0) (to-uint value) (to-uint (- 0 value)))
)

;; Integration functions for other contracts

;; Get outbreak risk for a specific location and timestamp
(define-read-only (get-outbreak-risk-for-location-and-time 
  (region (string-ascii 50)) 
  (timestamp uint) 
  (time-window uint)
)
  (let (
    (regional-risk (default-to 
      { current-risk-level: u10, active-diseases: (list), total-outbreaks: u0, last-assessment: u0, risk-factors: "" }
      (map-get? location-risk-levels { region: region })))
    (time-diff (if (> timestamp (get last-assessment regional-risk)) 
                 (- timestamp (get last-assessment regional-risk))
                 (- (get last-assessment regional-risk) timestamp)))
  )
    ;; Return risk data if within time window
    (if (< time-diff time-window)
      {
        risk-level: (get current-risk-level regional-risk),
        active-diseases: (get active-diseases regional-risk),
        total-outbreaks: (get total-outbreaks regional-risk),
        time-relevance: (- u100 (min u90 (/ (* time-diff u90) time-window)))
      }
      {
        risk-level: u10, ;; Default minimal risk if data is stale
        active-diseases: (list),
        total-outbreaks: u0,
        time-relevance: u10
      }
    )
  )
)

;; Check if there are active outbreaks affecting specific species
(define-read-only (has-active-outbreaks-affecting-species 
  (species (string-ascii 20)) 
  (region (string-ascii 50))
)
  (let (
    (regional-risk (map-get? location-risk-levels { region: region }))
  )
    (match regional-risk
      risk-info
      (> (get current-risk-level risk-info) u30) ;; Risk above moderate level
      false ;; No risk data available
    )
  )
)

;; Get disease correlation score for mortality verification
(define-read-only (get-disease-correlation-score 
  (cause-of-death (string-ascii 100))
  (region (string-ascii 50))
  (timestamp uint)
)
  (let (
    (outbreak-risk (get-outbreak-risk-for-location-and-time region timestamp u2000)) ;; 2000 block window
    (risk-level (get risk-level outbreak-risk))
    (time-relevance (get time-relevance outbreak-risk))
    (cause-correlation (if (is-eq cause-of-death "disease") u100 u20))
  )
    ;; Calculate correlation score based on multiple factors
    (/ (+ (* risk-level u3) (* time-relevance u2) (* cause-correlation u5)) u10)
  )
)

;; Get nearby outbreak information for claims verification
(define-read-only (get-nearby-outbreak-info (region (string-ascii 50)) (timestamp uint))
  (let (
    (regional-risk (map-get? location-risk-levels { region: region }))
  )
    (match regional-risk
      risk-info
      {
        has-recent-outbreaks: (> (get total-outbreaks risk-info) u0),
        risk-level: (get current-risk-level risk-info),
        affected-species: (get active-diseases risk-info),
        assessment-age: (- timestamp (get last-assessment risk-info))
      }
      {
        has-recent-outbreaks: false,
        risk-level: u10,
        affected-species: (list),
        assessment-age: u99999
      }
    )
  )
)

