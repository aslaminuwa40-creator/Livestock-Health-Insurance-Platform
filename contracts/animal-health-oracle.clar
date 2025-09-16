;; title: animal-health-oracle
;; version: 1.0.0
;; summary: IoT-enabled livestock health monitoring and disease outbreak tracking system
;; description: Integration with IoT health monitors and veterinary disease databases for livestock insurance

;; Error constants
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-device-offline (err u105))
(define-constant err-invalid-health-data (err u106))
(define-constant err-outbreak-active (err u107))

;; Contract owner
(define-data-var contract-owner principal tx-sender)
(define-data-var next-animal-id uint u1)
(define-data-var disease-outbreak-active bool false)
(define-data-var outbreak-severity uint u0)
(define-data-var total-animals-registered uint u0)

;; Animal registration and health data maps
(define-map animals
  { animal-id: (string-ascii 64) }
  {
    owner: principal,
    species: (string-ascii 32),
    age: uint,
    weight: uint,
    iot-device-id: (string-ascii 64),
    registration-height: uint,
    active: bool,
    insurance-value: uint,
    risk-score: uint
  }
)

;; Real-time health data from IoT devices
(define-map health-data
  { animal-id: (string-ascii 64), timestamp: uint }
  {
    heart-rate: uint,
    temperature: uint,
    activity-level: uint,
    respiratory-rate: uint,
    location-lat: int,
    location-lon: int,
    device-status: (string-ascii 16),
    alert-level: uint
  }
)

;; Disease outbreak tracking
(define-map disease-outbreaks
  { outbreak-id: uint }
  {
    disease-name: (string-ascii 64),
    location-lat: int,
    location-lon: int,
    severity: uint,
    radius-km: uint,
    reported-height: uint,
    reporter: principal,
    confirmed: bool,
    affected-count: uint
  }
)

;; IoT device registry
(define-map iot-devices
  { device-id: (string-ascii 64) }
  {
    manufacturer: (string-ascii 32),
    model: (string-ascii 32),
    firmware-version: (string-ascii 16),
    last-ping: uint,
    battery-level: uint,
    status: (string-ascii 16),
    registered-height: uint
  }
)

;; Authorized veterinarians for disease reporting
(define-map authorized-vets
  { vet-address: principal }
  { name: (string-ascii 64), license-number: (string-ascii 32), active: bool }
)

;; Health trends and analysis
(define-map health-trends
  { animal-id: (string-ascii 64) }
  {
    avg-heart-rate: uint,
    avg-temperature: uint,
    avg-activity: uint,
    trend-score: uint,
    last-updated: uint,
    data-points: uint
  }
)

;; Register a new animal with IoT device
(define-public (register-animal (animal-id (string-ascii 64)) (species (string-ascii 32)) (age uint) (weight uint) (iot-device-id (string-ascii 64)) (insurance-value uint))
  (let
    (
      (existing-animal (map-get? animals { animal-id: animal-id }))
      (device-exists (map-get? iot-devices { device-id: iot-device-id }))
    )
    (asserts! (is-none existing-animal) err-already-exists)
    (asserts! (> age u0) err-invalid-params)
    (asserts! (> weight u0) err-invalid-params)
    (asserts! (> insurance-value u0) err-invalid-params)
    
    ;; Register IoT device if not exists
    (if (is-none device-exists)
      (map-set iot-devices { device-id: iot-device-id }
        {
          manufacturer: "Generic",
          model: "Health-Monitor-v1",
          firmware-version: "1.0.0",
          last-ping: stacks-block-height,
          battery-level: u100,
          status: "active",
          registered-height: stacks-block-height
        }
      )
      true
    )
    
    ;; Register animal
    (map-set animals { animal-id: animal-id }
      {
        owner: tx-sender,
        species: species,
        age: age,
        weight: weight,
        iot-device-id: iot-device-id,
        registration-height: stacks-block-height,
        active: true,
        insurance-value: insurance-value,
        risk-score: u50 ;; Initial neutral risk score
      }
    )
    
    ;; Update counter
    (var-set total-animals-registered (+ (var-get total-animals-registered) u1))
    (ok animal-id)
  )
)

;; Update health data from IoT device
(define-public (update-health-data (animal-id (string-ascii 64)) (heart-rate uint) (temperature uint) (activity-level uint) (respiratory-rate uint) (location-lat int) (location-lon int))
  (let
    (
      (animal (unwrap! (map-get? animals { animal-id: animal-id }) err-not-found))
      (device (unwrap! (map-get? iot-devices { device-id: (get iot-device-id animal) }) err-not-found))
      (timestamp stacks-block-height)
      (alert-level (calculate-alert-level heart-rate temperature activity-level))
    )
    (asserts! (get active animal) err-invalid-params)
    (asserts! (is-eq (get status device) "active") err-device-offline)
    (asserts! (and (> heart-rate u20) (< heart-rate u200)) err-invalid-health-data)
    (asserts! (and (> temperature u350) (< temperature u420)) err-invalid-health-data) ;; 35-42 degrees C in tenths
    
    ;; Store health data
    (map-set health-data { animal-id: animal-id, timestamp: timestamp }
      {
        heart-rate: heart-rate,
        temperature: temperature,
        activity-level: activity-level,
        respiratory-rate: respiratory-rate,
        location-lat: location-lat,
        location-lon: location-lon,
        device-status: "active",
        alert-level: alert-level
      }
    )
    
    ;; Update device ping
    (map-set iot-devices { device-id: (get iot-device-id animal) }
      (merge device { last-ping: stacks-block-height })
    )
    
    ;; Update health trends and risk score
    (begin
      (update-health-trends animal-id heart-rate temperature activity-level)
      (update-risk-score animal-id alert-level)
      (ok timestamp)
    )
  )
)

;; Report disease outbreak
(define-public (report-disease-outbreak (disease-name (string-ascii 64)) (location-lat int) (location-lon int) (severity uint) (radius-km uint))
  (let
    (
      (vet (map-get? authorized-vets { vet-address: tx-sender }))
      (outbreak-id (var-get next-animal-id))
    )
    (asserts! (is-some vet) err-unauthorized)
    (asserts! (get active (unwrap-panic vet)) err-unauthorized)
    (asserts! (and (>= severity u1) (<= severity u5)) err-invalid-params)
    (asserts! (> radius-km u0) err-invalid-params)
    
    ;; Register outbreak
    (map-set disease-outbreaks { outbreak-id: outbreak-id }
      {
        disease-name: disease-name,
        location-lat: location-lat,
        location-lon: location-lon,
        severity: severity,
        radius-km: radius-km,
        reported-height: stacks-block-height,
        reporter: tx-sender,
        confirmed: false,
        affected-count: u0
      }
    )
    
    ;; Update global outbreak status if severe
    (if (>= severity u4)
      (begin
        (var-set disease-outbreak-active true)
        (var-set outbreak-severity severity)
      )
      true
    )
    
    (var-set next-animal-id (+ outbreak-id u1))
    (ok outbreak-id)
  )
)

;; Authorize veterinarian
(define-public (authorize-vet (vet-address principal) (name (string-ascii 64)) (license-number (string-ascii 32)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (map-set authorized-vets { vet-address: vet-address }
      { name: name, license-number: license-number, active: true }
    )
    (ok true)
  )
)

;; Get animal health status
(define-read-only (get-animal-info (animal-id (string-ascii 64)))
  (map-get? animals { animal-id: animal-id })
)

;; Get latest health data
(define-read-only (get-latest-health-data (animal-id (string-ascii 64)))
  (let
    (
      (latest-timestamp (- stacks-block-height u1))
    )
    (map-get? health-data { animal-id: animal-id, timestamp: latest-timestamp })
  )
)

;; Get disease outbreak info
(define-read-only (get-outbreak-info (outbreak-id uint))
  (map-get? disease-outbreaks { outbreak-id: outbreak-id })
)

;; Check if outbreak is active in area
(define-read-only (is-outbreak-active-in-area (location-lat int) (location-lon int))
  (var-get disease-outbreak-active)
)

;; Get health trends
(define-read-only (get-health-trends (animal-id (string-ascii 64)))
  (map-get? health-trends { animal-id: animal-id })
)

;; Calculate insurance risk score based on health data
(define-read-only (calculate-risk-score (animal-id (string-ascii 64)))
  (match (map-get? animals { animal-id: animal-id })
    animal (ok (get risk-score animal))
    err-not-found
  )
)

;; Get IoT device status
(define-read-only (get-device-status (device-id (string-ascii 64)))
  (map-get? iot-devices { device-id: device-id })
)

;; Private helper functions
(define-private (calculate-alert-level (heart-rate uint) (temperature uint) (activity-level uint))
  (let
    (
      (hr-alert (if (or (< heart-rate u40) (> heart-rate u120)) u2 u0))
      (temp-alert (if (or (< temperature u370) (> temperature u410)) u2 u0))
      (activity-alert (if (< activity-level u10) u1 u0))
    )
    (+ hr-alert temp-alert activity-alert)
  )
)

(define-private (update-health-trends (animal-id (string-ascii 64)) (heart-rate uint) (temperature uint) (activity-level uint))
  (let
    (
      (existing-trend (map-get? health-trends { animal-id: animal-id }))
    )
    (match existing-trend
      trend
      (let
        (
          (data-points (+ (get data-points trend) u1))
          (new-avg-hr (/ (+ (* (get avg-heart-rate trend) (get data-points trend)) heart-rate) data-points))
          (new-avg-temp (/ (+ (* (get avg-temperature trend) (get data-points trend)) temperature) data-points))
          (new-avg-activity (/ (+ (* (get avg-activity trend) (get data-points trend)) activity-level) data-points))
        )
        (map-set health-trends { animal-id: animal-id }
          {
            avg-heart-rate: new-avg-hr,
            avg-temperature: new-avg-temp,
            avg-activity: new-avg-activity,
            trend-score: (calculate-trend-score new-avg-hr new-avg-temp new-avg-activity),
            last-updated: stacks-block-height,
            data-points: data-points
          }
        )
      )
      ;; First data point
      (map-set health-trends { animal-id: animal-id }
        {
          avg-heart-rate: heart-rate,
          avg-temperature: temperature,
          avg-activity: activity-level,
          trend-score: u50,
          last-updated: stacks-block-height,
          data-points: u1
        }
      )
    )
    true
  )
)

(define-private (calculate-trend-score (avg-hr uint) (avg-temp uint) (avg-activity uint))
  (let
    (
      (hr-score (if (and (>= avg-hr u60) (<= avg-hr u80)) u20 u10))
      (temp-score (if (and (>= avg-temp u380) (<= avg-temp u395)) u20 u10))
      (activity-score (if (>= avg-activity u50) u20 u10))
    )
    (+ hr-score temp-score activity-score)
  )
)

(define-private (update-risk-score (animal-id (string-ascii 64)) (alert-level uint))
  (let
    (
      (animal (unwrap! (map-get? animals { animal-id: animal-id }) err-not-found))
      (current-risk (get risk-score animal))
      (outbreak-factor (if (var-get disease-outbreak-active) u10 u0))
      (new-risk (+ current-risk alert-level outbreak-factor))
      (adjusted-risk (if (> new-risk u100) u100 new-risk))
    )
    (map-set animals { animal-id: animal-id }
      (merge animal { risk-score: adjusted-risk })
    )
    adjusted-risk
  )
)

