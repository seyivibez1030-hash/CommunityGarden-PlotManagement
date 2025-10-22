;; Gardening Community Rewards Contract
;; Token incentives for tool donors, composting volunteers, and food donation contributors

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-insufficient-balance (err u402))
(define-constant err-invalid-amount (err u403))
(define-constant err-unauthorized (err u404))
(define-constant err-already-claimed (err u405))

;; Reward points per activity
(define-constant points-tool-donation u100)
(define-constant points-compost-contribution u50)
(define-constant points-food-donation u75)
(define-constant points-volunteer-hour u25)
(define-constant points-plot-maintenance u30)
(define-constant points-seed-sharing u40)

;; Reward tiers
(define-constant tier-bronze u1)
(define-constant tier-silver u2)
(define-constant tier-gold u3)
(define-constant tier-platinum u4)

;; Tier thresholds
(define-constant threshold-silver u500)
(define-constant threshold-gold u1000)
(define-constant threshold-platinum u2000)

;; Data Variables
(define-data-var total-points-issued uint u0)
(define-data-var total-members uint u0)
(define-data-var reward-counter uint u0)
(define-data-var season-counter uint u0)

;; Data Maps
(define-map member-balances
  principal
  {
    points: uint,
    total-earned: uint,
    total-redeemed: uint,
    tier: uint,
    joined-date: uint,
    last-activity: uint
  }
)

(define-map activity-log
  { member: principal, activity-id: uint }
  {
    activity-type: (string-ascii 100),
    points-earned: uint,
    timestamp: uint,
    description: (string-ascii 200)
  }
)

(define-map volunteer-hours
  principal
  {
    total-hours: uint,
    last-logged: uint,
    verified-hours: uint
  }
)

(define-map rewards-catalog
  uint
  {
    reward-id: uint,
    name: (string-ascii 100),
    description: (string-ascii 200),
    points-cost: uint,
    available-quantity: uint,
    active: bool
  }
)

(define-map reward-redemptions
  { member: principal, reward-id: uint, redemption-date: uint }
  {
    quantity: uint,
    fulfilled: bool
  }
)

(define-map leaderboard
  { season: uint, position: uint }
  {
    member: principal,
    total-points: uint,
    activities-count: uint
  }
)

(define-map seasonal-distributions
  { season: uint, member: principal }
  {
    bonus-points: uint,
    distributed: bool,
    distribution-date: uint
  }
)

(define-map member-achievements
  { member: principal, achievement-type: (string-ascii 50) }
  {
    earned: bool,
    earned-date: uint,
    description: (string-ascii 200)
  }
)

;; Read-only functions
(define-read-only (get-member-balance (member principal))
  (map-get? member-balances member)
)

(define-read-only (get-volunteer-hours (member principal))
  (map-get? volunteer-hours member)
)

(define-read-only (get-reward (reward-id uint))
  (map-get? rewards-catalog reward-id)
)

(define-read-only (get-activity (member principal) (activity-id uint))
  (map-get? activity-log { member: member, activity-id: activity-id })
)

(define-read-only (get-leaderboard-entry (season uint) (position uint))
  (map-get? leaderboard { season: season, position: position })
)

(define-read-only (get-total-points-issued)
  (ok (var-get total-points-issued))
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-member-tier (member principal))
  (let
    (
      (balance (default-to
        { points: u0, total-earned: u0, total-redeemed: u0, tier: tier-bronze, joined-date: u0, last-activity: u0 }
        (map-get? member-balances member)
      ))
    )
    (ok (get tier balance))
  )
)

;; Private helper functions
(define-private (calculate-tier (total-points uint))
  (if (>= total-points threshold-platinum)
    tier-platinum
    (if (>= total-points threshold-gold)
      tier-gold
      (if (>= total-points threshold-silver)
        tier-silver
        tier-bronze
      )
    )
  )
)

;; Public functions - Member Management
(define-public (register-member)
  (let
    (
      (existing-member (map-get? member-balances tx-sender))
    )
    (asserts! (is-none existing-member) err-unauthorized)
    
    (map-set member-balances tx-sender
      {
        points: u0,
        total-earned: u0,
        total-redeemed: u0,
        tier: tier-bronze,
        joined-date: stacks-block-height,
        last-activity: stacks-block-height
      }
    )
    
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

;; Public functions - Points Awards
(define-public (award-points (member principal) (points uint) (activity-type (string-ascii 100)) (description (string-ascii 200)))
  (let
    (
      (balance (unwrap! (map-get? member-balances member) err-not-found))
      (new-total (+ (get total-earned balance) points))
      (new-tier (calculate-tier new-total))
      (activity-id (+ u1 (get last-activity balance)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> points u0) err-invalid-amount)
    
    (map-set member-balances member
      {
        points: (+ (get points balance) points),
        total-earned: new-total,
        total-redeemed: (get total-redeemed balance),
        tier: new-tier,
        joined-date: (get joined-date balance),
        last-activity: stacks-block-height
      }
    )
    
    (map-set activity-log { member: member, activity-id: activity-id }
      {
        activity-type: activity-type,
        points-earned: points,
        timestamp: stacks-block-height,
        description: description
      }
    )
    
    (var-set total-points-issued (+ (var-get total-points-issued) points))
    (ok true)
  )
)

(define-public (award-tool-donation (member principal) (tool-name (string-ascii 100)))
  (award-points member points-tool-donation "Tool Donation" tool-name)
)

(define-public (award-compost-contribution (member principal) (amount-kg uint))
  (let
    (
      (points (* amount-kg points-compost-contribution))
    )
    (award-points member points "Compost Contribution" "Compost contribution")
  )
)

(define-public (award-food-donation (member principal) (weight-kg uint))
  (let
    (
      (points (* weight-kg points-food-donation))
    )
    (award-points member points "Food Donation" "Donated produce")
  )
)

;; Public functions - Volunteer Hours
(define-public (log-volunteer-hours (hours uint))
  (let
    (
      (volunteer-data (default-to
        { total-hours: u0, last-logged: u0, verified-hours: u0 }
        (map-get? volunteer-hours tx-sender)
      ))
      (balance (unwrap! (map-get? member-balances tx-sender) err-not-found))
      (points-to-award (* hours points-volunteer-hour))
    )
    (asserts! (> hours u0) err-invalid-amount)
    
    (map-set volunteer-hours tx-sender
      {
        total-hours: (+ (get total-hours volunteer-data) hours),
        last-logged: stacks-block-height,
        verified-hours: (get verified-hours volunteer-data)
      }
    )
    
    (award-points tx-sender points-to-award "Volunteer Hours" "Logged volunteer hours")
  )
)

(define-public (verify-volunteer-hours (member principal) (hours uint))
  (let
    (
      (volunteer-data (unwrap! (map-get? volunteer-hours member) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set volunteer-hours member
      (merge volunteer-data { verified-hours: (+ (get verified-hours volunteer-data) hours) })
    )
    
    (ok true)
  )
)

;; Public functions - Rewards Catalog
(define-public (add-reward (name (string-ascii 100)) (description (string-ascii 200)) (points-cost uint) (quantity uint))
  (let
    (
      (new-reward-id (+ (var-get reward-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> points-cost u0) err-invalid-amount)
    
    (map-set rewards-catalog new-reward-id
      {
        reward-id: new-reward-id,
        name: name,
        description: description,
        points-cost: points-cost,
        available-quantity: quantity,
        active: true
      }
    )
    (var-set reward-counter new-reward-id)
    (ok new-reward-id)
  )
)

(define-public (redeem-reward (reward-id uint) (quantity uint))
  (let
    (
      (reward (unwrap! (map-get? rewards-catalog reward-id) err-not-found))
      (balance (unwrap! (map-get? member-balances tx-sender) err-not-found))
      (total-cost (* (get points-cost reward) quantity))
    )
    (asserts! (get active reward) err-unauthorized)
    (asserts! (>= (get available-quantity reward) quantity) err-invalid-amount)
    (asserts! (>= (get points balance) total-cost) err-insufficient-balance)
    
    (map-set member-balances tx-sender
      {
        points: (- (get points balance) total-cost),
        total-earned: (get total-earned balance),
        total-redeemed: (+ (get total-redeemed balance) total-cost),
        tier: (get tier balance),
        joined-date: (get joined-date balance),
        last-activity: stacks-block-height
      }
    )
    
    (map-set rewards-catalog reward-id
      (merge reward { available-quantity: (- (get available-quantity reward) quantity) })
    )
    
    (map-set reward-redemptions { member: tx-sender, reward-id: reward-id, redemption-date: stacks-block-height }
      { quantity: quantity, fulfilled: false }
    )
    
    (ok true)
  )
)

;; Public functions - Seasonal Distribution
(define-public (distribute-seasonal-bonus (season uint) (member principal) (bonus-points uint))
  (let
    (
      (balance (unwrap! (map-get? member-balances member) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? seasonal-distributions { season: season, member: member })) err-already-claimed)
    
    (map-set member-balances member
      (merge balance {
        points: (+ (get points balance) bonus-points),
        total-earned: (+ (get total-earned balance) bonus-points)
      })
    )
    
    (map-set seasonal-distributions { season: season, member: member }
      {
        bonus-points: bonus-points,
        distributed: true,
        distribution-date: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Public functions - Achievements
(define-public (grant-achievement (member principal) (achievement-type (string-ascii 50)) (description (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set member-achievements { member: member, achievement-type: achievement-type }
      {
        earned: true,
        earned-date: stacks-block-height,
        description: description
      }
    )
    
    (ok true)
  )
)


;; title: gardening-community-rewards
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

