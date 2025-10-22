;; Resource Sharing System Contract
;; Manages tool libraries, water schedules, compost access, and seed exchanges

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-not-available (err u203))
(define-constant err-already-checked-out (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-invalid-time (err u206))

;; Resource types
(define-constant type-tool u1)
(define-constant type-seed u2)
(define-constant type-compost u3)
(define-constant type-water u4)

;; Resource status
(define-constant status-available u0)
(define-constant status-checked-out u1)
(define-constant status-maintenance u2)
(define-constant status-reserved u3)

;; Data Variables
(define-data-var tool-counter uint u0)
(define-data-var schedule-counter uint u0)
(define-data-var seed-exchange-counter uint u0)
(define-data-var compost-bin-counter uint u0)

;; Data Maps
(define-map tools
  uint
  {
    tool-id: uint,
    name: (string-ascii 100),
    description: (string-ascii 200),
    status: uint,
    checked-out-by: (optional principal),
    checkout-date: uint,
    due-date: uint,
    donor: principal
  }
)

(define-map tool-checkouts
  { tool-id: uint, user: principal }
  { checkout-date: uint, return-date: uint, returned: bool }
)

(define-map water-schedules
  uint
  {
    schedule-id: uint,
    gardener: principal,
    plot-number: uint,
    scheduled-block: uint,
    duration: uint,
    day-of-week: uint,
    active: bool
  }
)

(define-map compost-bins
  uint
  {
    bin-id: uint,
    location: (string-ascii 100),
    capacity: uint,
    current-level: uint,
    last-turned: uint,
    ready-for-use: bool,
    assigned-maintainer: (optional principal)
  }
)

(define-map compost-access-log
  { bin-id: uint, user: principal, access-date: uint }
  { amount-added: uint, amount-taken: uint }
)

(define-map seed-exchanges
  uint
  {
    exchange-id: uint,
    seed-type: (string-ascii 100),
    quantity: uint,
    donor: principal,
    available: bool,
    listed-date: uint,
    description: (string-ascii 200)
  }
)

(define-map seed-transactions
  { exchange-id: uint, recipient: principal }
  { quantity-taken: uint, transaction-date: uint }
)

;; Read-only functions
(define-read-only (get-tool (tool-id uint))
  (map-get? tools tool-id)
)

(define-read-only (get-water-schedule (schedule-id uint))
  (map-get? water-schedules schedule-id)
)

(define-read-only (get-compost-bin (bin-id uint))
  (map-get? compost-bins bin-id)
)

(define-read-only (get-seed-exchange (exchange-id uint))
  (map-get? seed-exchanges exchange-id)
)

(define-read-only (get-tool-checkout (tool-id uint) (user principal))
  (map-get? tool-checkouts { tool-id: tool-id, user: user })
)

(define-read-only (get-total-tools)
  (ok (var-get tool-counter))
)

(define-read-only (get-total-schedules)
  (ok (var-get schedule-counter))
)

(define-read-only (is-tool-available (tool-id uint))
  (match (map-get? tools tool-id)
    tool (ok (is-eq (get status tool) status-available))
    (err err-not-found)
  )
)

;; Public functions - Tools
(define-public (add-tool (name (string-ascii 100)) (description (string-ascii 200)))
  (let
    (
      (new-tool-id (+ (var-get tool-counter) u1))
    )
    (map-set tools new-tool-id
      {
        tool-id: new-tool-id,
        name: name,
        description: description,
        status: status-available,
        checked-out-by: none,
        checkout-date: u0,
        due-date: u0,
        donor: tx-sender
      }
    )
    (var-set tool-counter new-tool-id)
    (ok new-tool-id)
  )
)

(define-public (checkout-tool (tool-id uint) (duration-blocks uint))
  (let
    (
      (tool (unwrap! (map-get? tools tool-id) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq (get status tool) status-available) err-not-available)
    
    (map-set tools tool-id
      (merge tool {
        status: status-checked-out,
        checked-out-by: (some tx-sender),
        checkout-date: current-block,
        due-date: (+ current-block duration-blocks)
      })
    )
    
    (map-set tool-checkouts { tool-id: tool-id, user: tx-sender }
      { checkout-date: current-block, return-date: u0, returned: false }
    )
    
    (ok true)
  )
)

(define-public (return-tool (tool-id uint))
  (let
    (
      (tool (unwrap! (map-get? tools tool-id) err-not-found))
      (current-user (unwrap! (get checked-out-by tool) err-unauthorized))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender current-user) err-unauthorized)
    
    (map-set tools tool-id
      (merge tool {
        status: status-available,
        checked-out-by: none,
        checkout-date: u0,
        due-date: u0
      })
    )
    
    (map-set tool-checkouts { tool-id: tool-id, user: tx-sender }
      { checkout-date: (get checkout-date tool), return-date: current-block, returned: true }
    )
    
    (ok true)
  )
)

(define-public (set-tool-maintenance (tool-id uint) (in-maintenance bool))
  (let
    (
      (tool (unwrap! (map-get? tools tool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set tools tool-id
      (merge tool {
        status: (if in-maintenance status-maintenance status-available)
      })
    )
    
    (ok true)
  )
)

;; Public functions - Water Schedules
(define-public (create-water-schedule (plot-number uint) (scheduled-block uint) (duration uint) (day-of-week uint))
  (let
    (
      (new-schedule-id (+ (var-get schedule-counter) u1))
    )
    (asserts! (> scheduled-block stacks-block-height) err-invalid-time)
    (asserts! (<= day-of-week u7) err-invalid-time)
    
    (map-set water-schedules new-schedule-id
      {
        schedule-id: new-schedule-id,
        gardener: tx-sender,
        plot-number: plot-number,
        scheduled-block: scheduled-block,
        duration: duration,
        day-of-week: day-of-week,
        active: true
      }
    )
    (var-set schedule-counter new-schedule-id)
    (ok new-schedule-id)
  )
)

(define-public (cancel-water-schedule (schedule-id uint))
  (let
    (
      (schedule (unwrap! (map-get? water-schedules schedule-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get gardener schedule)) err-unauthorized)
    
    (map-set water-schedules schedule-id
      (merge schedule { active: false })
    )
    
    (ok true)
  )
)

;; Public functions - Compost
(define-public (create-compost-bin (location (string-ascii 100)) (capacity uint))
  (let
    (
      (new-bin-id (+ (var-get compost-bin-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set compost-bins new-bin-id
      {
        bin-id: new-bin-id,
        location: location,
        capacity: capacity,
        current-level: u0,
        last-turned: stacks-block-height,
        ready-for-use: false,
        assigned-maintainer: none
      }
    )
    (var-set compost-bin-counter new-bin-id)
    (ok new-bin-id)
  )
)

(define-public (add-to-compost (bin-id uint) (amount uint))
  (let
    (
      (bin (unwrap! (map-get? compost-bins bin-id) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (<= (+ (get current-level bin) amount) (get capacity bin)) err-not-available)
    
    (map-set compost-bins bin-id
      (merge bin { current-level: (+ (get current-level bin) amount) })
    )
    
    (map-set compost-access-log { bin-id: bin-id, user: tx-sender, access-date: current-block }
      { amount-added: amount, amount-taken: u0 }
    )
    
    (ok true)
  )
)

(define-public (take-from-compost (bin-id uint) (amount uint))
  (let
    (
      (bin (unwrap! (map-get? compost-bins bin-id) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (get ready-for-use bin) err-not-available)
    (asserts! (<= amount (get current-level bin)) err-not-available)
    
    (map-set compost-bins bin-id
      (merge bin { current-level: (- (get current-level bin) amount) })
    )
    
    (map-set compost-access-log { bin-id: bin-id, user: tx-sender, access-date: current-block }
      { amount-added: u0, amount-taken: amount }
    )
    
    (ok true)
  )
)

(define-public (turn-compost (bin-id uint))
  (let
    (
      (bin (unwrap! (map-get? compost-bins bin-id) err-not-found))
    )
    (map-set compost-bins bin-id
      (merge bin { last-turned: stacks-block-height, ready-for-use: true })
    )
    
    (ok true)
  )
)

;; Public functions - Seed Exchange
(define-public (list-seeds (seed-type (string-ascii 100)) (quantity uint) (description (string-ascii 200)))
  (let
    (
      (new-exchange-id (+ (var-get seed-exchange-counter) u1))
    )
    (map-set seed-exchanges new-exchange-id
      {
        exchange-id: new-exchange-id,
        seed-type: seed-type,
        quantity: quantity,
        donor: tx-sender,
        available: true,
        listed-date: stacks-block-height,
        description: description
      }
    )
    (var-set seed-exchange-counter new-exchange-id)
    (ok new-exchange-id)
  )
)

(define-public (take-seeds (exchange-id uint) (quantity uint))
  (let
    (
      (exchange (unwrap! (map-get? seed-exchanges exchange-id) err-not-found))
    )
    (asserts! (get available exchange) err-not-available)
    (asserts! (<= quantity (get quantity exchange)) err-not-available)
    
    (map-set seed-exchanges exchange-id
      (merge exchange {
        quantity: (- (get quantity exchange) quantity),
        available: (> (- (get quantity exchange) quantity) u0)
      })
    )
    
    (map-set seed-transactions { exchange-id: exchange-id, recipient: tx-sender }
      { quantity-taken: quantity, transaction-date: stacks-block-height }
    )
    
    (ok true)
  )
)

(define-public (remove-seed-listing (exchange-id uint))
  (let
    (
      (exchange (unwrap! (map-get? seed-exchanges exchange-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get donor exchange)) err-unauthorized)
    
    (map-set seed-exchanges exchange-id
      (merge exchange { available: false })
    )
    
    (ok true)
  )
)

;; title: resource-sharing-system
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

