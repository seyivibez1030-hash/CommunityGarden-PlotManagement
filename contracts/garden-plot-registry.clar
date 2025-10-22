;; Garden Plot Registry Contract
;; Tracks plot assignments, waiting lists, size allocations, and accessibility features

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-plot (err u103))
(define-constant err-plot-occupied (err u104))
(define-constant err-not-on-waitlist (err u105))
(define-constant err-invalid-size (err u106))

;; Plot sizes
(define-constant size-small u1)
(define-constant size-medium u2)
(define-constant size-large u3)

;; Plot status
(define-constant status-available u0)
(define-constant status-assigned u1)
(define-constant status-maintenance u2)

;; Data Variables
(define-data-var plot-counter uint u0)
(define-data-var waitlist-counter uint u0)

;; Data Maps
(define-map plots
  uint
  {
    plot-number: uint,
    size: uint,
    assigned-to: (optional principal),
    status: uint,
    accessibility-features: (string-ascii 200),
    assignment-date: uint,
    renewal-date: uint
  }
)

(define-map gardener-plots
  principal
  { plot-id: uint, active: bool }
)

(define-map waitlist
  uint
  {
    gardener: principal,
    requested-size: uint,
    position: uint,
    join-date: uint,
    special-needs: (string-ascii 200)
  }
)

(define-map waitlist-positions
  principal
  { position: uint, active: bool }
)

;; Read-only functions
(define-read-only (get-plot (plot-id uint))
  (map-get? plots plot-id)
)

(define-read-only (get-gardener-plot (gardener principal))
  (map-get? gardener-plots gardener)
)

(define-read-only (get-waitlist-entry (position uint))
  (map-get? waitlist position)
)

(define-read-only (get-gardener-waitlist-position (gardener principal))
  (map-get? waitlist-positions gardener)
)

(define-read-only (get-total-plots)
  (ok (var-get plot-counter))
)

(define-read-only (get-waitlist-length)
  (ok (var-get waitlist-counter))
)

(define-read-only (is-plot-available (plot-id uint))
  (match (map-get? plots plot-id)
    plot (ok (is-eq (get status plot) status-available))
    (err err-not-found)
  )
)

;; Public functions
(define-public (create-plot (size uint) (accessibility-features (string-ascii 200)))
  (let
    (
      (new-plot-id (+ (var-get plot-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (or (is-eq size size-small) (or (is-eq size size-medium) (is-eq size size-large))) err-invalid-size)
    
    (map-set plots new-plot-id
      {
        plot-number: new-plot-id,
        size: size,
        assigned-to: none,
        status: status-available,
        accessibility-features: accessibility-features,
        assignment-date: u0,
        renewal-date: u0
      }
    )
    (var-set plot-counter new-plot-id)
    (ok new-plot-id)
  )
)

(define-public (assign-plot (plot-id uint) (gardener principal) (renewal-blocks uint))
  (let
    (
      (plot (unwrap! (map-get? plots plot-id) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status plot) status-available) err-plot-occupied)
    
    (map-set plots plot-id
      (merge plot {
        assigned-to: (some gardener),
        status: status-assigned,
        assignment-date: current-block,
        renewal-date: (+ current-block renewal-blocks)
      })
    )
    
    (map-set gardener-plots gardener
      { plot-id: plot-id, active: true }
    )
    
    (ok true)
  )
)

(define-public (release-plot (plot-id uint))
  (let
    (
      (plot (unwrap! (map-get? plots plot-id) err-not-found))
      (assigned-gardener (unwrap! (get assigned-to plot) err-invalid-plot))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender assigned-gardener)) err-owner-only)
    
    (map-set plots plot-id
      (merge plot {
        assigned-to: none,
        status: status-available,
        assignment-date: u0,
        renewal-date: u0
      })
    )
    
    (map-set gardener-plots assigned-gardener
      { plot-id: u0, active: false }
    )
    
    (ok true)
  )
)

(define-public (join-waitlist (requested-size uint) (special-needs (string-ascii 200)))
  (let
    (
      (new-position (+ (var-get waitlist-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (or (is-eq requested-size size-small) (or (is-eq requested-size size-medium) (is-eq requested-size size-large))) err-invalid-size)
    (asserts! (is-none (map-get? waitlist-positions tx-sender)) err-already-exists)
    
    (map-set waitlist new-position
      {
        gardener: tx-sender,
        requested-size: requested-size,
        position: new-position,
        join-date: current-block,
        special-needs: special-needs
      }
    )
    
    (map-set waitlist-positions tx-sender
      { position: new-position, active: true }
    )
    
    (var-set waitlist-counter new-position)
    (ok new-position)
  )
)

(define-public (leave-waitlist)
  (let
    (
      (position-info (unwrap! (map-get? waitlist-positions tx-sender) err-not-on-waitlist))
    )
    (asserts! (get active position-info) err-not-on-waitlist)
    
    (map-set waitlist-positions tx-sender
      { position: (get position position-info), active: false }
    )
    
    (ok true)
  )
)

(define-public (set-plot-maintenance (plot-id uint) (in-maintenance bool))
  (let
    (
      (plot (unwrap! (map-get? plots plot-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set plots plot-id
      (merge plot {
        status: (if in-maintenance status-maintenance status-available)
      })
    )
    
    (ok true)
  )
)

(define-public (renew-plot (plot-id uint) (additional-blocks uint))
  (let
    (
      (plot (unwrap! (map-get? plots plot-id) err-not-found))
      (assigned-gardener (unwrap! (get assigned-to plot) err-invalid-plot))
    )
    (asserts! (is-eq tx-sender assigned-gardener) err-owner-only)
    (asserts! (is-eq (get status plot) status-assigned) err-invalid-plot)
    
    (map-set plots plot-id
      (merge plot {
        renewal-date: (+ (get renewal-date plot) additional-blocks)
      })
    )
    
    (ok true)
  )
)

(define-public (update-accessibility-features (plot-id uint) (new-features (string-ascii 200)))
  (let
    (
      (plot (unwrap! (map-get? plots plot-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set plots plot-id
      (merge plot { accessibility-features: new-features })
    )
    
    (ok true)
  )
)

(define-public (transfer-plot (plot-id uint) (new-gardener principal))
  (let
    (
      (plot (unwrap! (map-get? plots plot-id) err-not-found))
      (current-gardener (unwrap! (get assigned-to plot) err-invalid-plot))
    )
    (asserts! (is-eq tx-sender current-gardener) err-owner-only)
    
    (map-set plots plot-id
      (merge plot { assigned-to: (some new-gardener) })
    )
    
    (map-set gardener-plots current-gardener
      { plot-id: u0, active: false }
    )
    
    (map-set gardener-plots new-gardener
      { plot-id: plot-id, active: true }
    )
    
    (ok true)
  )
)

;; title: garden-plot-registry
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

