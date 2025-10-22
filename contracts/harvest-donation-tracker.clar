;; Harvest Donation Tracker Contract
;; Logs produce donations to food banks, tracks surplus sharing, and coordinates distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-quantity (err u303))
(define-constant err-unauthorized (err u304))
(define-constant err-invalid-status (err u305))

;; Donation status
(define-constant status-pending u0)
(define-constant status-confirmed u1)
(define-constant status-picked-up u2)
(define-constant status-delivered u3)
(define-constant status-cancelled u4)

;; Produce categories
(define-constant category-vegetables u1)
(define-constant category-fruits u2)
(define-constant category-herbs u3)
(define-constant category-flowers u4)

;; Data Variables
(define-data-var donation-counter uint u0)
(define-data-var food-bank-counter uint u0)
(define-data-var distribution-counter uint u0)
(define-data-var total-donated-weight uint u0)

;; Data Maps
(define-map donations
  uint
  {
    donation-id: uint,
    donor: principal,
    produce-type: (string-ascii 100),
    category: uint,
    quantity: uint,
    weight-kg: uint,
    donation-date: uint,
    status: uint,
    food-bank-id: uint,
    pickup-date: uint,
    notes: (string-ascii 200)
  }
)

(define-map donor-stats
  principal
  {
    total-donations: uint,
    total-weight: uint,
    last-donation-date: uint,
    active-donor: bool
  }
)

(define-map food-banks
  uint
  {
    food-bank-id: uint,
    name: (string-ascii 100),
    contact: (string-ascii 100),
    address: (string-ascii 200),
    verified: bool,
    total-received: uint,
    registration-date: uint
  }
)

(define-map distribution-events
  uint
  {
    event-id: uint,
    food-bank-id: uint,
    coordinator: principal,
    scheduled-date: uint,
    actual-date: uint,
    total-items: uint,
    total-weight: uint,
    completed: bool
  }
)

(define-map surplus-sharing
  { donor: principal, recipient: principal, share-date: uint }
  {
    produce-type: (string-ascii 100),
    quantity: uint,
    shared: bool
  }
)

(define-map seasonal-stats
  { season: uint, year: uint }
  {
    total-donations: uint,
    total-weight: uint,
    total-donors: uint,
    total-recipients: uint
  }
)

;; Read-only functions
(define-read-only (get-donation (donation-id uint))
  (map-get? donations donation-id)
)

(define-read-only (get-donor-stats (donor principal))
  (map-get? donor-stats donor)
)

(define-read-only (get-food-bank (food-bank-id uint))
  (map-get? food-banks food-bank-id)
)

(define-read-only (get-distribution-event (event-id uint))
  (map-get? distribution-events event-id)
)

(define-read-only (get-total-donations)
  (ok (var-get donation-counter))
)

(define-read-only (get-total-donated-weight)
  (ok (var-get total-donated-weight))
)

(define-read-only (get-seasonal-stats (season uint) (year uint))
  (map-get? seasonal-stats { season: season, year: year })
)

;; Public functions - Donations
(define-public (register-donation (produce-type (string-ascii 100)) (category uint) (quantity uint) (weight-kg uint) (food-bank-id uint) (notes (string-ascii 200)))
  (let
    (
      (new-donation-id (+ (var-get donation-counter) u1))
      (current-block stacks-block-height)
      (donor-info (default-to 
        { total-donations: u0, total-weight: u0, last-donation-date: u0, active-donor: false }
        (map-get? donor-stats tx-sender)
      ))
    )
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (> weight-kg u0) err-invalid-quantity)
    
    (map-set donations new-donation-id
      {
        donation-id: new-donation-id,
        donor: tx-sender,
        produce-type: produce-type,
        category: category,
        quantity: quantity,
        weight-kg: weight-kg,
        donation-date: current-block,
        status: status-pending,
        food-bank-id: food-bank-id,
        pickup-date: u0,
        notes: notes
      }
    )
    
    (map-set donor-stats tx-sender
      {
        total-donations: (+ (get total-donations donor-info) u1),
        total-weight: (+ (get total-weight donor-info) weight-kg),
        last-donation-date: current-block,
        active-donor: true
      }
    )
    
    (var-set donation-counter new-donation-id)
    (var-set total-donated-weight (+ (var-get total-donated-weight) weight-kg))
    (ok new-donation-id)
  )
)

(define-public (confirm-donation (donation-id uint))
  (let
    (
      (donation (unwrap! (map-get? donations donation-id) err-not-found))
      (food-bank (unwrap! (map-get? food-banks (get food-bank-id donation)) err-not-found))
    )
    (asserts! (get verified food-bank) err-unauthorized)
    (asserts! (is-eq (get status donation) status-pending) err-invalid-status)
    
    (map-set donations donation-id
      (merge donation { status: status-confirmed })
    )
    
    (ok true)
  )
)

(define-public (mark-picked-up (donation-id uint))
  (let
    (
      (donation (unwrap! (map-get? donations donation-id) err-not-found))
    )
    (asserts! (is-eq (get status donation) status-confirmed) err-invalid-status)
    
    (map-set donations donation-id
      (merge donation { 
        status: status-picked-up,
        pickup-date: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (mark-delivered (donation-id uint))
  (let
    (
      (donation (unwrap! (map-get? donations donation-id) err-not-found))
      (food-bank-id (get food-bank-id donation))
      (food-bank (unwrap! (map-get? food-banks food-bank-id) err-not-found))
    )
    (asserts! (is-eq (get status donation) status-picked-up) err-invalid-status)
    
    (map-set donations donation-id
      (merge donation { status: status-delivered })
    )
    
    (map-set food-banks food-bank-id
      (merge food-bank { 
        total-received: (+ (get total-received food-bank) (get weight-kg donation))
      })
    )
    
    (ok true)
  )
)

(define-public (cancel-donation (donation-id uint))
  (let
    (
      (donation (unwrap! (map-get? donations donation-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get donor donation)) err-unauthorized)
    (asserts! (is-eq (get status donation) status-pending) err-invalid-status)
    
    (map-set donations donation-id
      (merge donation { status: status-cancelled })
    )
    
    (ok true)
  )
)

;; Public functions - Food Banks
(define-public (register-food-bank (name (string-ascii 100)) (contact (string-ascii 100)) (address (string-ascii 200)))
  (let
    (
      (new-food-bank-id (+ (var-get food-bank-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set food-banks new-food-bank-id
      {
        food-bank-id: new-food-bank-id,
        name: name,
        contact: contact,
        address: address,
        verified: false,
        total-received: u0,
        registration-date: stacks-block-height
      }
    )
    (var-set food-bank-counter new-food-bank-id)
    (ok new-food-bank-id)
  )
)

(define-public (verify-food-bank (food-bank-id uint))
  (let
    (
      (food-bank (unwrap! (map-get? food-banks food-bank-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set food-banks food-bank-id
      (merge food-bank { verified: true })
    )
    
    (ok true)
  )
)

;; Public functions - Distribution
(define-public (create-distribution-event (food-bank-id uint) (scheduled-date uint) (estimated-weight uint))
  (let
    (
      (new-event-id (+ (var-get distribution-counter) u1))
    )
    (asserts! (> scheduled-date stacks-block-height) err-invalid-status)
    
    (map-set distribution-events new-event-id
      {
        event-id: new-event-id,
        food-bank-id: food-bank-id,
        coordinator: tx-sender,
        scheduled-date: scheduled-date,
        actual-date: u0,
        total-items: u0,
        total-weight: estimated-weight,
        completed: false
      }
    )
    (var-set distribution-counter new-event-id)
    (ok new-event-id)
  )
)

(define-public (complete-distribution-event (event-id uint) (actual-items uint) (actual-weight uint))
  (let
    (
      (event (unwrap! (map-get? distribution-events event-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get coordinator event)) err-unauthorized)
    (asserts! (not (get completed event)) err-invalid-status)
    
    (map-set distribution-events event-id
      (merge event {
        actual-date: stacks-block-height,
        total-items: actual-items,
        total-weight: actual-weight,
        completed: true
      })
    )
    
    (ok true)
  )
)

;; Public functions - Surplus Sharing
(define-public (share-surplus (recipient principal) (produce-type (string-ascii 100)) (quantity uint))
  (let
    (
      (current-block stacks-block-height)
    )
    (asserts! (> quantity u0) err-invalid-quantity)
    
    (map-set surplus-sharing { donor: tx-sender, recipient: recipient, share-date: current-block }
      {
        produce-type: produce-type,
        quantity: quantity,
        shared: true
      }
    )
    
    (ok true)
  )
)

;; Public functions - Seasonal Stats
(define-public (update-seasonal-stats (season uint) (year uint))
  (let
    (
      (current-stats (default-to
        { total-donations: u0, total-weight: u0, total-donors: u0, total-recipients: u0 }
        (map-get? seasonal-stats { season: season, year: year })
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set seasonal-stats { season: season, year: year }
      (merge current-stats {
        total-donations: (var-get donation-counter),
        total-weight: (var-get total-donated-weight)
      })
    )
    
    (ok true)
  )
)

(define-public (update-donation-notes (donation-id uint) (new-notes (string-ascii 200)))
  (let
    (
      (donation (unwrap! (map-get? donations donation-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get donor donation)) err-unauthorized)
    
    (map-set donations donation-id
      (merge donation { notes: new-notes })
    )
    
    (ok true)
  )
)

;; title: harvest-donation-tracker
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

