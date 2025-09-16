;; title: animal-health-monitor
;; version: 1.0.0
;; summary: IoT wearable integration for livestock vital signs and behavior monitoring
;; description: This contract manages IoT device integration, health data collection,
;;              and provides real-time monitoring capabilities for livestock health.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_ANIMAL (err u101))
(define-constant ERR_INVALID_DEVICE (err u102))
(define-constant ERR_INVALID_HEALTH_DATA (err u103))
(define-constant ERR_DEVICE_ALREADY_REGISTERED (err u104))
(define-constant ERR_ANIMAL_NOT_FOUND (err u105))
(define-constant ERR_DEVICE_NOT_FOUND (err u106))
(define-constant ERR_THRESHOLD_OUT_OF_RANGE (err u107))

;; Health status constants
(define-constant HEALTH_EXCELLENT u100)
(define-constant HEALTH_GOOD u80)
(define-constant HEALTH_FAIR u60)
(define-constant HEALTH_POOR u40)
(define-constant HEALTH_CRITICAL u20)

;; Data Variables
(define-data-var total-animals uint u0)
(define-data-var total-devices uint u0)
(define-data-var last-health-check-block uint u0)
(define-data-var monitoring-active bool true)

;; Animal registry map
(define-map animals
  { animal-id: (string-ascii 50) }
  {
    owner: principal,
    device-id: (string-ascii 50),
    species: (string-ascii 20),
    age-months: uint,
    weight-kg: uint,
    registration-block: uint,
    status: (string-ascii 20)
  }
)

;; IoT Device registry
(define-map iot-devices
  { device-id: (string-ascii 50) }
  {
    animal-id: (string-ascii 50),
    device-type: (string-ascii 30),
    manufacturer: (string-ascii 50),
    firmware-version: (string-ascii 20),
    battery-level: uint,
    registration-block: uint,
    last-sync-block: uint,
    is-active: bool
  }
)

;; Health data storage
(define-map health-records
  { animal-id: (string-ascii 50), timestamp: uint }
  {
    heart-rate: uint,
    body-temperature: uint,
    activity-level: uint,
    rumination-time: uint,
    steps-count: uint,
    location-x: uint,
    location-y: uint,
    data-quality: uint
  }
)

;; Health thresholds for alerts
(define-map health-thresholds
  { animal-id: (string-ascii 50) }
  {
    min-heart-rate: uint,
    max-heart-rate: uint,
    min-temperature: uint,
    max-temperature: uint,
    min-activity: uint,
    max-rumination: uint
  }
)

;; Health scores and trends
(define-map health-scores
  { animal-id: (string-ascii 50) }
  {
    current-score: uint,
    previous-score: uint,
    trend: (string-ascii 20),
    last-updated: uint,
    alert-level: uint
  }
)

;; Alert tracking
(define-map health-alerts
  { alert-id: uint }
  {
    animal-id: (string-ascii 50),
    alert-type: (string-ascii 30),
    severity: uint,
    description: (string-ascii 200),
    timestamp: uint,
    resolved: bool
  }
)

(define-data-var alert-counter uint u0)

;; Public Functions

;; Register a new animal with IoT device
(define-public (register-animal 
  (animal-id (string-ascii 50))
  (device-id (string-ascii 50))
  (species (string-ascii 20))
  (age-months uint)
  (weight-kg uint)
  (device-type (string-ascii 30))
  (manufacturer (string-ascii 50))
  (firmware-version (string-ascii 20))
)
  (let (
    (current-animals (var-get total-animals))
    (current-devices (var-get total-devices))
  )
    ;; Check if animal already exists
    (asserts! (is-none (map-get? animals { animal-id: animal-id })) ERR_INVALID_ANIMAL)
    ;; Check if device already exists
    (asserts! (is-none (map-get? iot-devices { device-id: device-id })) ERR_DEVICE_ALREADY_REGISTERED)
    
    ;; Register the animal
    (map-set animals 
      { animal-id: animal-id }
      {
        owner: tx-sender,
        device-id: device-id,
        species: species,
        age-months: age-months,
        weight-kg: weight-kg,
        registration-block: stacks-block-height,
        status: "active"
      }
    )
    
    ;; Register the IoT device
    (map-set iot-devices
      { device-id: device-id }
      {
        animal-id: animal-id,
        device-type: device-type,
        manufacturer: manufacturer,
        firmware-version: firmware-version,
        battery-level: u100,
        registration-block: stacks-block-height,
        last-sync-block: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Set default health thresholds
    (map-set health-thresholds
      { animal-id: animal-id }
      {
        min-heart-rate: u60,
        max-heart-rate: u120,
        min-temperature: u380,
        max-temperature: u395,
        min-activity: u300,
        max-rumination: u480
      }
    )
    
    ;; Initialize health score
    (map-set health-scores
      { animal-id: animal-id }
      {
        current-score: HEALTH_GOOD,
        previous-score: HEALTH_GOOD,
        trend: "stable",
        last-updated: stacks-block-height,
        alert-level: u0
      }
    )
    
    ;; Update counters
    (var-set total-animals (+ current-animals u1))
    (var-set total-devices (+ current-devices u1))
    
    (ok { animal-id: animal-id, device-id: device-id, status: "registered" })
  )
)

;; Update health data from IoT sensors
(define-public (update-health-data
  (animal-id (string-ascii 50))
  (heart-rate uint)
  (body-temperature uint)
  (activity-level uint)
  (rumination-time uint)
  (steps-count uint)
  (location-x uint)
  (location-y uint)
)
  (let (
    (animal-info (unwrap! (map-get? animals { animal-id: animal-id }) ERR_ANIMAL_NOT_FOUND))
    (device-id (get device-id animal-info))
    (device-info (unwrap! (map-get? iot-devices { device-id: device-id }) ERR_DEVICE_NOT_FOUND))
    (current-timestamp stacks-block-height)
  )
    ;; Validate device is active
    (asserts! (get is-active device-info) ERR_INVALID_DEVICE)
    ;; Validate health data ranges
    (asserts! (and (> heart-rate u0) (< heart-rate u200)) ERR_INVALID_HEALTH_DATA)
    (asserts! (and (> body-temperature u350) (< body-temperature u420)) ERR_INVALID_HEALTH_DATA)
    (asserts! (< activity-level u1000) ERR_INVALID_HEALTH_DATA)
    
    ;; Store health record
    (map-set health-records
      { animal-id: animal-id, timestamp: current-timestamp }
      {
        heart-rate: heart-rate,
        body-temperature: body-temperature,
        activity-level: activity-level,
        rumination-time: rumination-time,
        steps-count: steps-count,
        location-x: location-x,
        location-y: location-y,
        data-quality: u100
      }
    )
    
    ;; Update device sync time
    (map-set iot-devices
      { device-id: device-id }
      (merge device-info { last-sync-block: current-timestamp })
    )
    
    ;; Calculate and update health score
    (try! (calculate-health-score animal-id heart-rate body-temperature activity-level rumination-time))
    
    ;; Update global health check block
    (var-set last-health-check-block current-timestamp)
    
    (ok { animal-id: animal-id, timestamp: current-timestamp, status: "updated" })
  )
)

;; Calculate comprehensive health score
(define-public (calculate-health-score
  (animal-id (string-ascii 50))
  (heart-rate uint)
  (body-temperature uint)
  (activity-level uint)
  (rumination-time uint)
)
  (let (
    (thresholds (unwrap! (map-get? health-thresholds { animal-id: animal-id }) ERR_ANIMAL_NOT_FOUND))
    (current-score-data (unwrap! (map-get? health-scores { animal-id: animal-id }) ERR_ANIMAL_NOT_FOUND))
    (heart-score (calculate-parameter-score heart-rate (get min-heart-rate thresholds) (get max-heart-rate thresholds)))
    (temp-score (calculate-parameter-score body-temperature (get min-temperature thresholds) (get max-temperature thresholds)))
    (activity-score (if (>= activity-level (get min-activity thresholds)) u100 u50))
    (rumination-score (if (<= rumination-time (get max-rumination thresholds)) u100 u70))
    (composite-score (/ (+ heart-score temp-score activity-score rumination-score) u4))
    (previous-score (get current-score current-score-data))
    (trend (if (> composite-score previous-score) "improving" 
           (if (< composite-score previous-score) "declining" "stable")))
    (alert-level (if (< composite-score u40) u3
                  (if (< composite-score u60) u2
                   (if (< composite-score u80) u1 u0))))
  )
    ;; Update health score
    (map-set health-scores
      { animal-id: animal-id }
      {
        current-score: composite-score,
        previous-score: previous-score,
        trend: trend,
        last-updated: stacks-block-height,
        alert-level: alert-level
      }
    )
    
    ;; Generate alert if needed
    (if (> alert-level u1)
      (try! (generate-health-alert animal-id alert-level composite-score))
      (ok true)
    )
    
    (ok composite-score)
  )
)

;; Set custom health thresholds for an animal
(define-public (set-health-thresholds
  (animal-id (string-ascii 50))
  (min-heart-rate uint)
  (max-heart-rate uint)
  (min-temperature uint)
  (max-temperature uint)
  (min-activity uint)
  (max-rumination uint)
)
  (let (
    (animal-info (unwrap! (map-get? animals { animal-id: animal-id }) ERR_ANIMAL_NOT_FOUND))
  )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get owner animal-info)) ERR_UNAUTHORIZED)
    ;; Validate thresholds
    (asserts! (and (> min-heart-rate u30) (< max-heart-rate u200)) ERR_THRESHOLD_OUT_OF_RANGE)
    (asserts! (and (> min-temperature u350) (< max-temperature u420)) ERR_THRESHOLD_OUT_OF_RANGE)
    
    (map-set health-thresholds
      { animal-id: animal-id }
      {
        min-heart-rate: min-heart-rate,
        max-heart-rate: max-heart-rate,
        min-temperature: min-temperature,
        max-temperature: max-temperature,
        min-activity: min-activity,
        max-rumination: max-rumination
      }
    )
    
    (ok { animal-id: animal-id, status: "thresholds-updated" })
  )
)

;; Generate health alert
(define-public (generate-health-alert
  (animal-id (string-ascii 50))
  (severity uint)
  (health-score uint)
)
  (let (
    (alert-id (+ (var-get alert-counter) u1))
    (description (if (is-eq severity u3) "Critical health condition detected"
                  (if (is-eq severity u2) "Poor health condition detected"
                   "Fair health condition detected")))
  )
    (map-set health-alerts
      { alert-id: alert-id }
      {
        animal-id: animal-id,
        alert-type: "health-decline",
        severity: severity,
        description: description,
        timestamp: stacks-block-height,
        resolved: false
      }
    )
    
    (var-set alert-counter alert-id)
    (ok alert-id)
  )
)

;; Read-only Functions

;; Get animal information
(define-read-only (get-animal-info (animal-id (string-ascii 50)))
  (map-get? animals { animal-id: animal-id })
)

;; Get device information
(define-read-only (get-device-info (device-id (string-ascii 50)))
  (map-get? iot-devices { device-id: device-id })
)

;; Get current health status
(define-read-only (get-health-status (animal-id (string-ascii 50)))
  (map-get? health-scores { animal-id: animal-id })
)

;; Get latest health record
(define-read-only (get-health-record (animal-id (string-ascii 50)) (timestamp uint))
  (map-get? health-records { animal-id: animal-id, timestamp: timestamp })
)

;; Get health thresholds
(define-read-only (get-health-thresholds (animal-id (string-ascii 50)))
  (map-get? health-thresholds { animal-id: animal-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-animals: (var-get total-animals),
    total-devices: (var-get total-devices),
    last-health-check: (var-get last-health-check-block),
    monitoring-active: (var-get monitoring-active)
  }
)

;; Get health verification data for external contracts
(define-read-only (get-health-verification-data (animal-id (string-ascii 50)) (timestamp uint))
  (let (
    (health-score-data (map-get? health-scores { animal-id: animal-id }))
    (animal-info (map-get? animals { animal-id: animal-id }))
  )
    (match health-score-data
      score-info
      {
        health-trend: (get trend score-info),
        current-score: (get current-score score-info),
        alert-level: (get alert-level score-info),
        last-updated: (get last-updated score-info),
        animal-status: (default-to "unknown" (and animal-info (some (get status animal-info))))
      }
      ;; Return default values if no health data found
      {
        health-trend: "unknown",
        current-score: u50,
        alert-level: u0,
        last-updated: u0,
        animal-status: "unknown"
      }
    )
  )
)

;; Check if animal has health alerts around a specific timestamp
(define-read-only (has-health-alerts-near-timestamp (animal-id (string-ascii 50)) (timestamp uint) (time-window uint))
  (let (
    (health-score-data (unwrap! (map-get? health-scores { animal-id: animal-id }) false))
    (last-updated (get last-updated health-score-data))
    (alert-level (get alert-level health-score-data))
    (time-diff (if (> timestamp last-updated) (- timestamp last-updated) (- last-updated timestamp)))
  )
    (and 
      (< time-diff time-window) ;; Within time window
      (> alert-level u1) ;; Has significant alerts
    )
  )
)

;; Get animal location for regional correlation
(define-read-only (get-animal-location (animal-id (string-ascii 50)))
  (let (
    (animal-info (unwrap! (map-get? animals { animal-id: animal-id }) none))
    (device-id (get device-id animal-info))
  )
    ;; In a real implementation, this would get the latest location from health records
    ;; For now, return a default location
    (some { region: "default-region", x: u100, y: u200 })
  )
)

;; Private Functions

;; Calculate parameter score based on thresholds
(define-private (calculate-parameter-score (value uint) (min-threshold uint) (max-threshold uint))
  (if (and (>= value min-threshold) (<= value max-threshold))
    u100
    (if (or (< value (* min-threshold u8 / u10)) (> value (* max-threshold u12 / u10)))
      u20
      u60
    )
  )
)

