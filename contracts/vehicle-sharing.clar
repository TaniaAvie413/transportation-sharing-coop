;; Vehicle Sharing Contract
;; Manages shared vehicle fleet including registration, reservations, usage tracking, and maintenance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-vehicle-unavailable (err u105))
(define-constant err-reservation-conflict (err u106))
(define-constant err-invalid-time (err u107))

;; Data Variables
(define-data-var next-vehicle-id uint u1)
(define-data-var next-reservation-id uint u1)
(define-data-var base-price-per-hour uint u1000000) ;; 1 STX per hour in micro-STX

;; Vehicle Types
(define-constant vehicle-type-car u1)
(define-constant vehicle-type-bike u2)
(define-constant vehicle-type-scooter u3)

;; Vehicle Status
(define-constant status-available u1)
(define-constant status-reserved u2)
(define-constant status-in-use u3)
(define-constant status-maintenance u4)

;; Data Maps
(define-map vehicles
  { vehicle-id: uint }
  {
    owner: principal,
    vehicle-type: uint,
    name: (string-ascii 50),
    status: uint,
    price-multiplier: uint,
    total-usage-hours: uint,
    maintenance-due: uint,
    created-at: uint
  }
)

(define-map reservations
  { reservation-id: uint }
  {
    vehicle-id: uint,
    user: principal,
    start-time: uint,
    end-time: uint,
    total-cost: uint,
    is-active: bool,
    created-at: uint
  }
)

(define-map user-reservations
  { user: principal, vehicle-id: uint }
  { reservation-count: uint }
)

(define-map vehicle-maintenance
  { vehicle-id: uint, maintenance-id: uint }
  {
    scheduled-at: uint,
    completed-at: uint,
    description: (string-ascii 200),
    cost: uint,
    is-completed: bool
  }
)

(define-map maintenance-counter
  { vehicle-id: uint }
  { count: uint }
)

;; Member Management
(define-map members
  { user: principal }
  {
    joined-at: uint,
    total-reservations: uint,
    total-usage-hours: uint,
    is-active: bool
  }
)

;; Read-Only Functions

(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

(define-read-only (get-reservation (reservation-id uint))
  (map-get? reservations { reservation-id: reservation-id })
)

(define-read-only (get-member (user principal))
  (map-get? members { user: user })
)

(define-read-only (get-base-price)
  (ok (var-get base-price-per-hour))
)

(define-read-only (calculate-rental-cost (vehicle-id uint) (hours uint))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle (ok (* (* (var-get base-price-per-hour) hours) (get price-multiplier vehicle)))
    err-not-found
  )
)

(define-read-only (is-vehicle-available (vehicle-id uint) (start-time uint) (end-time uint))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle (ok (is-eq (get status vehicle) status-available))
    err-not-found
  )
)

(define-read-only (get-user-reservation-count (user principal) (vehicle-id uint))
  (default-to 
    { reservation-count: u0 }
    (map-get? user-reservations { user: user, vehicle-id: vehicle-id })
  )
)

;; Public Functions

;; Register a new vehicle
(define-public (register-vehicle (vehicle-type uint) (name (string-ascii 50)) (price-multiplier uint))
  (let
    (
      (vehicle-id (var-get next-vehicle-id))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-some (map-get? members { user: tx-sender })))
              err-unauthorized)
    (asserts! (or (is-eq vehicle-type vehicle-type-car)
                  (is-eq vehicle-type vehicle-type-bike)
                  (is-eq vehicle-type vehicle-type-scooter))
              err-invalid-input)
    (asserts! (> price-multiplier u0) err-invalid-input)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: tx-sender,
        vehicle-type: vehicle-type,
        name: name,
        status: status-available,
        price-multiplier: price-multiplier,
        total-usage-hours: u0,
        maintenance-due: u0,
        created-at: stacks-block-height
      }
    )
    
    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

;; Register as a member
(define-public (register-member)
  (let
    (
      (existing-member (map-get? members { user: tx-sender }))
    )
    (asserts! (is-none existing-member) err-already-exists)
    
    (map-set members
      { user: tx-sender }
      {
        joined-at: stacks-block-height,
        total-reservations: u0,
        total-usage-hours: u0,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Create a reservation
(define-public (create-reservation (vehicle-id uint) (start-time uint) (end-time uint))
  (let
    (
      (reservation-id (var-get next-reservation-id))
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (member (unwrap! (map-get? members { user: tx-sender }) err-unauthorized))
      (duration-hours (/ (- end-time start-time) u3600))
      (total-cost (unwrap! (calculate-rental-cost vehicle-id duration-hours) err-invalid-input))
    )
    (asserts! (get is-active member) err-unauthorized)
    (asserts! (is-eq (get status vehicle) status-available) err-vehicle-unavailable)
    (asserts! (< start-time end-time) err-invalid-time)
    (asserts! (>= start-time stacks-block-height) err-invalid-time)
    
    ;; Update vehicle status
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { status: status-reserved })
    )
    
    ;; Create reservation
    (map-set reservations
      { reservation-id: reservation-id }
      {
        vehicle-id: vehicle-id,
        user: tx-sender,
        start-time: start-time,
        end-time: end-time,
        total-cost: total-cost,
        is-active: true,
        created-at: stacks-block-height
      }
    )
    
    ;; Update user reservation count
    (let
      (
        (user-res-data (get-user-reservation-count tx-sender vehicle-id))
      )
      (map-set user-reservations
        { user: tx-sender, vehicle-id: vehicle-id }
        { reservation-count: (+ (get reservation-count user-res-data) u1) }
      )
    )
    
    ;; Update member stats
    (map-set members
      { user: tx-sender }
      (merge member { 
        total-reservations: (+ (get total-reservations member) u1)
      })
    )
    
    (var-set next-reservation-id (+ reservation-id u1))
    (ok reservation-id)
  )
)

;; Complete a reservation
(define-public (complete-reservation (reservation-id uint))
  (let
    (
      (reservation (unwrap! (map-get? reservations { reservation-id: reservation-id }) err-not-found))
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id reservation) }) err-not-found))
      (member (unwrap! (map-get? members { user: tx-sender }) err-unauthorized))
      (duration-hours (/ (- (get end-time reservation) (get start-time reservation)) u3600))
    )
    (asserts! (is-eq tx-sender (get user reservation)) err-unauthorized)
    (asserts! (get is-active reservation) err-invalid-input)
    
    ;; Update reservation
    (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation { is-active: false })
    )
    
    ;; Update vehicle
    (map-set vehicles
      { vehicle-id: (get vehicle-id reservation) }
      (merge vehicle { 
        status: status-available,
        total-usage-hours: (+ (get total-usage-hours vehicle) duration-hours)
      })
    )
    
    ;; Update member usage
    (map-set members
      { user: tx-sender }
      (merge member { 
        total-usage-hours: (+ (get total-usage-hours member) duration-hours)
      })
    )
    
    (ok true)
  )
)

;; Schedule maintenance
(define-public (schedule-maintenance (vehicle-id uint) (description (string-ascii 200)) (scheduled-at uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (maintenance-data (default-to { count: u0 } (map-get? maintenance-counter { vehicle-id: vehicle-id })))
      (maintenance-id (get count maintenance-data))
    )
    (asserts! (is-eq tx-sender (get owner vehicle)) err-unauthorized)
    
    ;; Update vehicle status
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { status: status-maintenance })
    )
    
    ;; Create maintenance record
    (map-set vehicle-maintenance
      { vehicle-id: vehicle-id, maintenance-id: maintenance-id }
      {
        scheduled-at: scheduled-at,
        completed-at: u0,
        description: description,
        cost: u0,
        is-completed: false
      }
    )
    
    ;; Update maintenance counter
    (map-set maintenance-counter
      { vehicle-id: vehicle-id }
      { count: (+ maintenance-id u1) }
    )
    
    (ok maintenance-id)
  )
)

;; Update vehicle status
(define-public (update-vehicle-status (vehicle-id uint) (new-status uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner vehicle)) err-unauthorized)
    (asserts! (or (is-eq new-status status-available)
                  (is-eq new-status status-maintenance))
              err-invalid-input)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { status: new-status })
    )
    (ok true)
  )
)

;; Update base price (owner only)
(define-public (set-base-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-price u0) err-invalid-input)
    (var-set base-price-per-hour new-price)
    (ok true)
  )
)

