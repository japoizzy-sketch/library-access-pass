;; Library Access Pass Smart Contract
;; A blockchain-based subscription system for digital and physical library resources

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-tier (err u103))
(define-constant err-subscription-expired (err u104))
(define-constant err-subscription-inactive (err u105))
(define-constant err-insufficient-payment (err u106))
(define-constant err-resource-unavailable (err u107))
(define-constant err-borrow-limit-reached (err u108))
(define-constant err-not-borrowed (err u109))
(define-constant err-unauthorized (err u110))
(define-constant err-invalid-resource-type (err u111))
(define-constant err-tier-access-denied (err u112))

;; Tier constants
(define-constant tier-basic u1)
(define-constant tier-standard u2)
(define-constant tier-premium u3)

;; Resource type constants
(define-constant resource-type-digital u1)
(define-constant resource-type-physical u2)

;; Time constants (in blocks, approximately 10 minutes per block)
(define-constant blocks-per-day u144)
(define-constant blocks-per-month u4320)
(define-constant borrow-period-days u14)

;; Data Variables
(define-data-var subscription-id-nonce uint u0)
(define-data-var resource-id-nonce uint u0)
(define-data-var borrow-record-nonce uint u0)
(define-data-var total-revenue uint u0)

;; Tier pricing (in micro-STX)
(define-data-var tier-basic-price uint u5000000)
(define-data-var tier-standard-price uint u10000000)
(define-data-var tier-premium-price uint u20000000)

;; Tier borrow limits
(define-data-var tier-basic-limit uint u3)
(define-data-var tier-standard-limit uint u7)
(define-data-var tier-premium-limit uint u15)

;; Data Maps

;; Subscription passes
(define-map subscriptions
  { pass-id: uint }
  {
    owner: principal,
    tier: uint,
    activated-at: uint,
    expires-at: uint,
    is-active: bool,
    total-borrows: uint,
    active-borrows: uint
  }
)

;; User to pass mapping
(define-map user-passes
  { user: principal }
  { pass-id: uint }
)

;; Library resources
(define-map resources
  { resource-id: uint }
  {
    title: (string-ascii 100),
    resource-type: uint,
    is-available: bool,
    current-borrower: (optional principal),
    required-tier: uint,
    total-borrows: uint,
    added-at: uint
  }
)

;; Borrow records
(define-map borrow-records
  { record-id: uint }
  {
    pass-id: uint,
    resource-id: uint,
    borrower: principal,
    borrowed-at: uint,
    due-at: uint,
    returned-at: (optional uint),
    is-overdue: bool
  }
)

;; Active borrows by pass
(define-map pass-active-borrows
  { pass-id: uint, resource-id: uint }
  { record-id: uint }
)

;; Hold/reservation system
(define-map resource-holds
  { resource-id: uint }
  { holder: principal, placed-at: uint }
)

;; Statistics tracking
(define-map library-stats
  { stat-key: (string-ascii 20) }
  { value: uint }
)

;; Private Functions

(define-private (get-tier-price (tier uint))
  (if (is-eq tier tier-basic)
    (var-get tier-basic-price)
    (if (is-eq tier tier-standard)
      (var-get tier-standard-price)
      (if (is-eq tier tier-premium)
        (var-get tier-premium-price)
        u0
      )
    )
  )
)

(define-private (get-tier-limit (tier uint))
  (if (is-eq tier tier-basic)
    (var-get tier-basic-limit)
    (if (is-eq tier tier-standard)
      (var-get tier-standard-limit)
      (if (is-eq tier tier-premium)
        (var-get tier-premium-limit)
        u0
      )
    )
  )
)

(define-private (is-subscription-valid (pass-id uint))
  (match (map-get? subscriptions { pass-id: pass-id })
    subscription
      (and
        (get is-active subscription)
        (> (get expires-at subscription) stacks-block-height)
      )
    false
  )
)

(define-private (can-access-resource (tier uint) (required-tier uint))
  (>= tier required-tier)
)

(define-private (increment-stat (key (string-ascii 20)) (amount uint))
  (match (map-get? library-stats { stat-key: key })
    current-stat
      (map-set library-stats
        { stat-key: key }
        { value: (+ (get value current-stat) amount) }
      )
    (map-set library-stats
      { stat-key: key }
      { value: amount }
    )
  )
)

;; Public Functions

;; Purchase a new subscription
(define-public (purchase-subscription (tier uint))
  (let
    (
      (caller tx-sender)
      (price (get-tier-price tier))
      (new-pass-id (+ (var-get subscription-id-nonce) u1))
      (expiry (+ stacks-block-height blocks-per-month))
    )
    (asserts! (or (is-eq tier tier-basic) (or (is-eq tier tier-standard) (is-eq tier tier-premium))) err-invalid-tier)
    (asserts! (is-none (map-get? user-passes { user: caller })) err-already-exists)
    (asserts! (> price u0) err-invalid-tier)
    
    (try! (stx-transfer? price caller (as-contract tx-sender)))
    
    (map-set subscriptions
      { pass-id: new-pass-id }
      {
        owner: caller,
        tier: tier,
        activated-at: stacks-block-height,
        expires-at: expiry,
        is-active: true,
        total-borrows: u0,
        active-borrows: u0
      }
    )
    
    (map-set user-passes
      { user: caller }
      { pass-id: new-pass-id }
    )
    
    (var-set subscription-id-nonce new-pass-id)
    (var-set total-revenue (+ (var-get total-revenue) price))
    (increment-stat "total-subscriptions" u1)
    
    (ok new-pass-id)
  )
)

;; Renew existing subscription
(define-public (renew-subscription (pass-id uint))
  (let
    (
      (caller tx-sender)
      (subscription (unwrap! (map-get? subscriptions { pass-id: pass-id }) err-not-found))
      (price (get-tier-price (get tier subscription)))
      (new-expiry (+ (get expires-at subscription) blocks-per-month))
    )
    (asserts! (is-eq caller (get owner subscription)) err-unauthorized)
    (asserts! (get is-active subscription) err-subscription-inactive)
    
    (try! (stx-transfer? price caller (as-contract tx-sender)))
    
    (map-set subscriptions
      { pass-id: pass-id }
      (merge subscription { expires-at: new-expiry })
    )
    
    (var-set total-revenue (+ (var-get total-revenue) price))
    (increment-stat "total-renewals" u1)
    
    (ok new-expiry)
  )
)

;; Add a new library resource
(define-public (add-resource (title (string-ascii 100)) (resource-type uint) (required-tier uint))
  (let
    (
      (new-resource-id (+ (var-get resource-id-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (or (is-eq resource-type resource-type-digital) (is-eq resource-type resource-type-physical)) err-invalid-resource-type)
    (asserts! (or (is-eq required-tier tier-basic) (or (is-eq required-tier tier-standard) (is-eq required-tier tier-premium))) err-invalid-tier)
    
    (map-set resources
      { resource-id: new-resource-id }
      {
        title: title,
        resource-type: resource-type,
        is-available: true,
        current-borrower: none,
        required-tier: required-tier,
        total-borrows: u0,
        added-at: stacks-block-height
      }
    )
    
    (var-set resource-id-nonce new-resource-id)
    (increment-stat "total-resources" u1)
    
    (ok new-resource-id)
  )
)

;; Borrow a resource
(define-public (borrow-resource (pass-id uint) (resource-id uint))
  (let
    (
      (caller tx-sender)
      (subscription (unwrap! (map-get? subscriptions { pass-id: pass-id }) err-not-found))
      (resource (unwrap! (map-get? resources { resource-id: resource-id }) err-not-found))
      (new-record-id (+ (var-get borrow-record-nonce) u1))
      (due-date (+ stacks-block-height (* borrow-period-days blocks-per-day)))
      (tier-limit (get-tier-limit (get tier subscription)))
    )
    (asserts! (is-eq caller (get owner subscription)) err-unauthorized)
    (asserts! (is-subscription-valid pass-id) err-subscription-expired)
    (asserts! (get is-available resource) err-resource-unavailable)
    (asserts! (< (get active-borrows subscription) tier-limit) err-borrow-limit-reached)
    (asserts! (can-access-resource (get tier subscription) (get required-tier resource)) err-tier-access-denied)
    
    ;; Update resource
    (map-set resources
      { resource-id: resource-id }
      (merge resource
        {
          is-available: false,
          current-borrower: (some caller),
          total-borrows: (+ (get total-borrows resource) u1)
        }
      )
    )
    
    ;; Create borrow record
    (map-set borrow-records
      { record-id: new-record-id }
      {
        pass-id: pass-id,
        resource-id: resource-id,
        borrower: caller,
        borrowed-at: stacks-block-height,
        due-at: due-date,
        returned-at: none,
        is-overdue: false
      }
    )
    
    ;; Track active borrow
    (map-set pass-active-borrows
      { pass-id: pass-id, resource-id: resource-id }
      { record-id: new-record-id }
    )
    
    ;; Update subscription
    (map-set subscriptions
      { pass-id: pass-id }
      (merge subscription
        {
          total-borrows: (+ (get total-borrows subscription) u1),
          active-borrows: (+ (get active-borrows subscription) u1)
        }
      )
    )
    
    (var-set borrow-record-nonce new-record-id)
    (increment-stat "total-borrows" u1)
    
    (ok new-record-id)
  )
)

;; Return a borrowed resource
(define-public (return-resource (record-id uint))
  (let
    (
      (caller tx-sender)
      (borrow-record (unwrap! (map-get? borrow-records { record-id: record-id }) err-not-found))
      (resource-id (get resource-id borrow-record))
      (pass-id (get pass-id borrow-record))
      (resource (unwrap! (map-get? resources { resource-id: resource-id }) err-not-found))
      (subscription (unwrap! (map-get? subscriptions { pass-id: pass-id }) err-not-found))
      (is-overdue (> stacks-block-height (get due-at borrow-record)))
    )
    (asserts! (is-eq caller (get borrower borrow-record)) err-unauthorized)
    (asserts! (is-none (get returned-at borrow-record)) err-not-borrowed)
    
    ;; Update resource availability
    (map-set resources
      { resource-id: resource-id }
      (merge resource
        {
          is-available: true,
          current-borrower: none
        }
      )
    )
    
    ;; Update borrow record
    (map-set borrow-records
      { record-id: record-id }
      (merge borrow-record
        {
          returned-at: (some stacks-block-height),
          is-overdue: is-overdue
        }
      )
    )
    
    ;; Remove active borrow tracking
    (map-delete pass-active-borrows { pass-id: pass-id, resource-id: resource-id })
    
    ;; Update subscription active borrows
    (map-set subscriptions
      { pass-id: pass-id }
      (merge subscription
        {
          active-borrows: (- (get active-borrows subscription) u1)
        }
      )
    )
    
    (increment-stat "total-returns" u1)
    (if is-overdue
      (increment-stat "overdue-returns" u1)
      true
    )
    
    (ok true)
  )
)

;; Place a hold on a checked-out resource
(define-public (place-hold (pass-id uint) (resource-id uint))
  (let
    (
      (caller tx-sender)
      (subscription (unwrap! (map-get? subscriptions { pass-id: pass-id }) err-not-found))
      (resource (unwrap! (map-get? resources { resource-id: resource-id }) err-not-found))
    )
    (asserts! (is-eq caller (get owner subscription)) err-unauthorized)
    (asserts! (is-subscription-valid pass-id) err-subscription-expired)
    (asserts! (not (get is-available resource)) err-resource-unavailable)
    (asserts! (is-none (map-get? resource-holds { resource-id: resource-id })) err-already-exists)
    
    (map-set resource-holds
      { resource-id: resource-id }
      { holder: caller, placed-at: stacks-block-height }
    )
    
    (increment-stat "total-holds" u1)
    
    (ok true)
  )
)

;; Update resource details
(define-public (update-resource (resource-id uint) (title (string-ascii 100)) (required-tier uint))
  (let
    (
      (resource (unwrap! (map-get? resources { resource-id: resource-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (or (is-eq required-tier tier-basic) (or (is-eq required-tier tier-standard) (is-eq required-tier tier-premium))) err-invalid-tier)
    
    (map-set resources
      { resource-id: resource-id }
      (merge resource
        {
          title: title,
          required-tier: required-tier
        }
      )
    )
    
    (ok true)
  )
)

;; Update tier pricing
(define-public (update-tier-pricing (tier uint) (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (or (is-eq tier tier-basic) (or (is-eq tier tier-standard) (is-eq tier tier-premium))) err-invalid-tier)
    
    (if (is-eq tier tier-basic)
      (var-set tier-basic-price new-price)
      (if (is-eq tier tier-standard)
        (var-set tier-standard-price new-price)
        (var-set tier-premium-price new-price)
      )
    )
    
    (ok true)
  )
)

;; Deactivate a subscription
(define-public (deactivate-subscription (pass-id uint))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions { pass-id: pass-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set subscriptions
      { pass-id: pass-id }
      (merge subscription { is-active: false })
    )
    
    (ok true)
  )
)

;; Withdraw revenue
(define-public (withdraw-revenue (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-revenue)) err-insufficient-payment)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set total-revenue (- (var-get total-revenue) amount))
    
    (ok true)
  )
)

;; Read-only Functions

;; Get subscription details
(define-read-only (get-subscription-details (pass-id uint))
  (map-get? subscriptions { pass-id: pass-id })
)

;; Get user's pass ID
(define-read-only (get-user-pass (user principal))
  (map-get? user-passes { user: user })
)

;; Get resource details
(define-read-only (get-resource-details (resource-id uint))
  (map-get? resources { resource-id: resource-id })
)

;; Get borrow record
(define-read-only (get-borrow-record (record-id uint))
  (map-get? borrow-records { record-id: record-id })
)

;; Get active borrow for a pass and resource
(define-read-only (get-active-borrow (pass-id uint) (resource-id uint))
  (map-get? pass-active-borrows { pass-id: pass-id, resource-id: resource-id })
)

;; Get resource hold
(define-read-only (get-resource-hold (resource-id uint))
  (map-get? resource-holds { resource-id: resource-id })
)

;; Get library statistic
(define-read-only (get-library-stat (key (string-ascii 20)))
  (map-get? library-stats { stat-key: key })
)

;; Get total revenue
(define-read-only (get-total-revenue)
  (ok (var-get total-revenue))
)

;; Get tier pricing
(define-read-only (get-tier-pricing (tier uint))
  (ok (get-tier-price tier))
)

;; Get tier borrow limit
(define-read-only (get-tier-borrow-limit (tier uint))
  (ok (get-tier-limit tier))
)

;; Check if subscription is valid
(define-read-only (check-subscription-validity (pass-id uint))
  (ok (is-subscription-valid pass-id))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Get current nonces
(define-read-only (get-nonces)
  (ok {
    subscription-nonce: (var-get subscription-id-nonce),
    resource-nonce: (var-get resource-id-nonce),
    borrow-nonce: (var-get borrow-record-nonce)
  })
)

;; title: library-access-pass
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

