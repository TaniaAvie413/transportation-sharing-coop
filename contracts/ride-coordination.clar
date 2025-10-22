;; Ride Coordination Contract
;; Manages ride sharing and carpooling among community members

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-input (err u204))
(define-constant err-ride-full (err u205))
(define-constant err-ride-cancelled (err u206))
(define-constant err-invalid-status (err u207))

;; Data Variables
(define-data-var next-ride-id uint u1)
(define-data-var next-match-id uint u1)
(define-data-var carbon-per-km uint u120) ;; grams of CO2 per km saved

;; Ride Status
(define-constant status-open u1)
(define-constant status-matched u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Ride Types
(define-constant ride-type-commute u1)
(define-constant ride-type-event u2)
(define-constant ride-type-onetime u3)

;; Data Maps
(define-map rides
  { ride-id: uint }
  {
    driver: principal,
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    departure-time: uint,
    available-seats: uint,
    total-seats: uint,
    cost-per-seat: uint,
    distance-km: uint,
    ride-type: uint,
    status: uint,
    created-at: uint
  }
)

(define-map ride-participants
  { ride-id: uint, participant: principal }
  {
    joined-at: uint,
    seat-count: uint,
    cost-share: uint,
    is-active: bool
  }
)

(define-map participant-counter
  { ride-id: uint }
  { count: uint }
)

(define-map user-rides
  { user: principal }
  {
    rides-offered: uint,
    rides-joined: uint,
    total-distance: uint,
    carbon-saved: uint,
    total-cost-shared: uint
  }
)

(define-map ride-matches
  { match-id: uint }
  {
    ride-id: uint,
    matched-user: principal,
    compatibility-score: uint,
    matched-at: uint,
    accepted: bool
  }
)

(define-map recurring-rides
  { user: principal, schedule-id: uint }
  {
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    days-of-week: uint,
    departure-time: uint,
    is-active: bool
  }
)

(define-map schedule-counter
  { user: principal }
  { count: uint }
)

;; Read-Only Functions

(define-read-only (get-ride (ride-id uint))
  (map-get? rides { ride-id: ride-id })
)

(define-read-only (get-participant (ride-id uint) (participant principal))
  (map-get? ride-participants { ride-id: ride-id, participant: participant })
)

(define-read-only (get-user-stats (user principal))
  (default-to
    {
      rides-offered: u0,
      rides-joined: u0,
      total-distance: u0,
      carbon-saved: u0,
      total-cost-shared: u0
    }
    (map-get? user-rides { user: user })
  )
)

(define-read-only (get-participant-count (ride-id uint))
  (default-to
    { count: u0 }
    (map-get? participant-counter { ride-id: ride-id })
  )
)

(define-read-only (calculate-carbon-savings (distance-km uint) (participants uint))
  (ok (* (* (var-get carbon-per-km) distance-km) participants))
)

(define-read-only (calculate-cost-per-person (total-cost uint) (participants uint))
  (if (> participants u0)
    (ok (/ total-cost participants))
    err-invalid-input
  )
)

(define-read-only (is-ride-available (ride-id uint))
  (match (map-get? rides { ride-id: ride-id })
    ride (ok (and 
              (is-eq (get status ride) status-open)
              (> (get available-seats ride) u0)
            ))
    err-not-found
  )
)

;; Public Functions

;; Post a new ride
(define-public (post-ride 
    (origin (string-ascii 100)) 
    (destination (string-ascii 100)) 
    (departure-time uint) 
    (total-seats uint)
    (cost-per-seat uint)
    (distance-km uint)
    (ride-type uint)
  )
  (let
    (
      (ride-id (var-get next-ride-id))
      (user-stats (get-user-stats tx-sender))
    )
    (asserts! (> total-seats u0) err-invalid-input)
    (asserts! (> distance-km u0) err-invalid-input)
    (asserts! (or (is-eq ride-type ride-type-commute)
                  (is-eq ride-type ride-type-event)
                  (is-eq ride-type ride-type-onetime))
              err-invalid-input)
    
    (map-set rides
      { ride-id: ride-id }
      {
        driver: tx-sender,
        origin: origin,
        destination: destination,
        departure-time: departure-time,
        available-seats: total-seats,
        total-seats: total-seats,
        cost-per-seat: cost-per-seat,
        distance-km: distance-km,
        ride-type: ride-type,
        status: status-open,
        created-at: stacks-block-height
      }
    )
    
    ;; Update user stats
    (map-set user-rides
      { user: tx-sender }
      (merge user-stats { rides-offered: (+ (get rides-offered user-stats) u1) })
    )
    
    (var-set next-ride-id (+ ride-id u1))
    (ok ride-id)
  )
)

;; Join a ride
(define-public (join-ride (ride-id uint) (seat-count uint))
  (let
    (
      (ride (unwrap! (map-get? rides { ride-id: ride-id }) err-not-found))
      (user-stats (get-user-stats tx-sender))
      (cost-share (* (get cost-per-seat ride) seat-count))
      (participant-data (get-participant-count ride-id))
      (carbon-savings (unwrap! (calculate-carbon-savings (get distance-km ride) seat-count) err-invalid-input))
    )
    (asserts! (not (is-eq tx-sender (get driver ride))) err-invalid-input)
    (asserts! (is-eq (get status ride) status-open) err-invalid-status)
    (asserts! (>= (get available-seats ride) seat-count) err-ride-full)
    (asserts! (> seat-count u0) err-invalid-input)
    
    ;; Update ride
    (map-set rides
      { ride-id: ride-id }
      (merge ride { 
        available-seats: (- (get available-seats ride) seat-count),
        status: (if (is-eq (- (get available-seats ride) seat-count) u0) status-matched status-open)
      })
    )
    
    ;; Add participant
    (map-set ride-participants
      { ride-id: ride-id, participant: tx-sender }
      {
        joined-at: stacks-block-height,
        seat-count: seat-count,
        cost-share: cost-share,
        is-active: true
      }
    )
    
    ;; Update participant counter
    (map-set participant-counter
      { ride-id: ride-id }
      { count: (+ (get count participant-data) u1) }
    )
    
    ;; Update user stats
    (map-set user-rides
      { user: tx-sender }
      (merge user-stats {
        rides-joined: (+ (get rides-joined user-stats) u1),
        total-distance: (+ (get total-distance user-stats) (get distance-km ride)),
        carbon-saved: (+ (get carbon-saved user-stats) carbon-savings),
        total-cost-shared: (+ (get total-cost-shared user-stats) cost-share)
      })
    )
    
    (ok true)
  )
)

;; Complete a ride
(define-public (complete-ride (ride-id uint))
  (let
    (
      (ride (unwrap! (map-get? rides { ride-id: ride-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get driver ride)) err-unauthorized)
    (asserts! (or (is-eq (get status ride) status-open)
                  (is-eq (get status ride) status-matched))
              err-invalid-status)
    
    (map-set rides
      { ride-id: ride-id }
      (merge ride { status: status-completed })
    )
    
    (ok true)
  )
)

;; Cancel a ride
(define-public (cancel-ride (ride-id uint))
  (let
    (
      (ride (unwrap! (map-get? rides { ride-id: ride-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get driver ride)) err-unauthorized)
    (asserts! (not (is-eq (get status ride) status-completed)) err-invalid-status)
    
    (map-set rides
      { ride-id: ride-id }
      (merge ride { status: status-cancelled })
    )
    
    (ok true)
  )
)

;; Leave a ride
(define-public (leave-ride (ride-id uint))
  (let
    (
      (ride (unwrap! (map-get? rides { ride-id: ride-id }) err-not-found))
      (participant (unwrap! (map-get? ride-participants { ride-id: ride-id, participant: tx-sender }) err-not-found))
      (user-stats (get-user-stats tx-sender))
    )
    (asserts! (get is-active participant) err-invalid-input)
    (asserts! (not (is-eq (get status ride) status-completed)) err-invalid-status)
    
    ;; Update participant status
    (map-set ride-participants
      { ride-id: ride-id, participant: tx-sender }
      (merge participant { is-active: false })
    )
    
    ;; Return seats to ride
    (map-set rides
      { ride-id: ride-id }
      (merge ride { 
        available-seats: (+ (get available-seats ride) (get seat-count participant)),
        status: status-open
      })
    )
    
    (ok true)
  )
)

;; Create recurring ride schedule
(define-public (create-recurring-schedule 
    (origin (string-ascii 100))
    (destination (string-ascii 100))
    (days-of-week uint)
    (departure-time uint)
  )
  (let
    (
      (schedule-data (default-to { count: u0 } (map-get? schedule-counter { user: tx-sender })))
      (schedule-id (get count schedule-data))
    )
    (map-set recurring-rides
      { user: tx-sender, schedule-id: schedule-id }
      {
        origin: origin,
        destination: destination,
        days-of-week: days-of-week,
        departure-time: departure-time,
        is-active: true
      }
    )
    
    (map-set schedule-counter
      { user: tx-sender }
      { count: (+ schedule-id u1) }
    )
    
    (ok schedule-id)
  )
)

;; Update carbon savings rate (owner only)
(define-public (set-carbon-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-rate u0) err-invalid-input)
    (var-set carbon-per-km new-rate)
    (ok true)
  )
)

;; Rate a ride participant
(define-public (rate-participant (ride-id uint) (participant principal) (rating uint))
  (let
    (
      (ride (unwrap! (map-get? rides { ride-id: ride-id }) err-not-found))
      (participant-data (unwrap! (map-get? ride-participants { ride-id: ride-id, participant: participant }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get driver ride)) err-unauthorized)
    (asserts! (is-eq (get status ride) status-completed) err-invalid-status)
    (asserts! (<= rating u5) err-invalid-input)
    
    (ok true)
  )
)

