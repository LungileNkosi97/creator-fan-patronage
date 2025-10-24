;; subscription-manager
;; Manages recurring fan subscriptions to creators with flexible billing cycles

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-tier (err u103))
(define-constant err-subscription-expired (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-invalid-duration (err u107))

;; Data Variables
(define-data-var subscription-id-nonce uint u0)
(define-data-var tier-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Data Maps

;; Store creator profiles
(define-map creators
  principal
  {
    active: bool,
    total-subscribers: uint,
    total-revenue: uint,
    joined-at: uint
  }
)

;; Store membership tiers created by creators
(define-map membership-tiers
  { creator: principal, tier-id: uint }
  {
    name: (string-ascii 50),
    price: uint,
    duration: uint, ;; in blocks
    benefits: (string-ascii 200),
    active: bool,
    subscriber-count: uint
  }
)

;; Store active subscriptions
(define-map subscriptions
  { subscriber: principal, creator: principal }
  {
    tier-id: uint,
    start-block: uint,
    end-block: uint,
    auto-renew: bool,
    total-paid: uint,
    is-gift: bool,
    gifted-by: (optional principal)
  }
)

;; Track subscription history
(define-map subscription-history
  { subscription-id: uint }
  {
    subscriber: principal,
    creator: principal,
    tier-id: uint,
    amount: uint,
    timestamp: uint,
    action: (string-ascii 20)
  }
)

;; Store content access control
(define-map content-access
  { content-id: (string-ascii 64), creator: principal }
  {
    required-tier: uint,
    created-at: uint,
    access-count: uint
  }
)

;; Read-only functions

(define-read-only (get-creator-info (creator principal))
  (map-get? creators creator)
)

(define-read-only (get-tier-info (creator principal) (tier-id uint))
  (map-get? membership-tiers { creator: creator, tier-id: tier-id })
)

(define-read-only (get-subscription (subscriber principal) (creator principal))
  (map-get? subscriptions { subscriber: subscriber, creator: creator })
)

(define-read-only (is-subscription-active (subscriber principal) (creator principal))
  (match (map-get? subscriptions { subscriber: subscriber, creator: creator })
    subscription (>= (get end-block subscription) stacks-block-height)
    false
  )
)

(define-read-only (can-access-content (subscriber principal) (content-id (string-ascii 64)) (creator principal))
  (match (map-get? content-access { content-id: content-id, creator: creator })
    content
      (match (map-get? subscriptions { subscriber: subscriber, creator: creator })
        subscription
          (and
            (>= (get end-block subscription) stacks-block-height)
            (>= (get tier-id subscription) (get required-tier content))
          )
        false
      )
    false
  )
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percentage)
)

(define-read-only (calculate-prorated-amount (old-price uint) (new-price uint) (blocks-remaining uint) (total-blocks uint))
  (let
    (
      (used-blocks (- total-blocks blocks-remaining))
      (used-amount (/ (* old-price used-blocks) total-blocks))
      (credit (- old-price used-amount))
    )
    (if (> new-price credit)
      (ok (- new-price credit))
      (ok u0)
    )
  )
)

;; Public functions

(define-public (register-creator)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? creators caller)) err-already-exists)
    (ok (map-set creators caller {
      active: true,
      total-subscribers: u0,
      total-revenue: u0,
      joined-at: stacks-block-height
    }))
  )
)

(define-public (create-membership-tier (name (string-ascii 50)) (price uint) (duration uint) (benefits (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (tier-id (var-get tier-id-nonce))
    )
    (asserts! (is-some (map-get? creators caller)) err-not-found)
    (asserts! (> price u0) err-invalid-amount)
    (asserts! (> duration u0) err-invalid-duration)
    (map-set membership-tiers
      { creator: caller, tier-id: tier-id }
      {
        name: name,
        price: price,
        duration: duration,
        benefits: benefits,
        active: true,
        subscriber-count: u0
      }
    )
    (var-set tier-id-nonce (+ tier-id u1))
    (ok tier-id)
  )
)

(define-public (subscribe (creator principal) (tier-id uint))
  (let
    (
      (subscriber tx-sender)
      (tier (unwrap! (map-get? membership-tiers { creator: creator, tier-id: tier-id }) err-not-found))
      (creator-info (unwrap! (map-get? creators creator) err-not-found))
      (subscription-record-id (var-get subscription-id-nonce))
    )
    (asserts! (get active tier) err-invalid-tier)
    (asserts! (get active creator-info) err-not-found)
    (map-set subscriptions
      { subscriber: subscriber, creator: creator }
      {
        tier-id: tier-id,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height (get duration tier)),
        auto-renew: true,
        total-paid: (get price tier),
        is-gift: false,
        gifted-by: none
      }
    )
    (map-set subscription-history
      { subscription-id: subscription-record-id }
      {
        subscriber: subscriber,
        creator: creator,
        tier-id: tier-id,
        amount: (get price tier),
        timestamp: stacks-block-height,
        action: "subscribe"
      }
    )
    (map-set creators creator (merge creator-info { total-subscribers: (+ (get total-subscribers creator-info) u1) }))
    (map-set membership-tiers
      { creator: creator, tier-id: tier-id }
      (merge tier { subscriber-count: (+ (get subscriber-count tier) u1) })
    )
    (var-set subscription-id-nonce (+ subscription-record-id u1))
    (ok true)
  )
)

(define-public (gift-subscription (recipient principal) (creator principal) (tier-id uint))
  (let
    (
      (gifter tx-sender)
      (tier (unwrap! (map-get? membership-tiers { creator: creator, tier-id: tier-id }) err-not-found))
      (creator-info (unwrap! (map-get? creators creator) err-not-found))
    )
    (asserts! (get active tier) err-invalid-tier)
    (map-set subscriptions
      { subscriber: recipient, creator: creator }
      {
        tier-id: tier-id,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height (get duration tier)),
        auto-renew: false,
        total-paid: (get price tier),
        is-gift: true,
        gifted-by: (some gifter)
      }
    )
    (map-set creators creator (merge creator-info { total-subscribers: (+ (get total-subscribers creator-info) u1) }))
    (ok true)
  )
)

(define-public (upgrade-tier (creator principal) (new-tier-id uint))
  (let
    (
      (subscriber tx-sender)
      (current-sub (unwrap! (map-get? subscriptions { subscriber: subscriber, creator: creator }) err-not-found))
      (new-tier (unwrap! (map-get? membership-tiers { creator: creator, tier-id: new-tier-id }) err-not-found))
      (old-tier (unwrap! (map-get? membership-tiers { creator: creator, tier-id: (get tier-id current-sub) }) err-not-found))
      (blocks-remaining (- (get end-block current-sub) stacks-block-height))
    )
    (asserts! (> (get end-block current-sub) stacks-block-height) err-subscription-expired)
    (asserts! (> new-tier-id (get tier-id current-sub)) err-invalid-tier)
    (map-set subscriptions
      { subscriber: subscriber, creator: creator }
      (merge current-sub { tier-id: new-tier-id })
    )
    (ok true)
  )
)

(define-public (cancel-subscription (creator principal))
  (let
    (
      (subscriber tx-sender)
      (subscription (unwrap! (map-get? subscriptions { subscriber: subscriber, creator: creator }) err-not-found))
    )
    (ok (map-set subscriptions
      { subscriber: subscriber, creator: creator }
      (merge subscription { auto-renew: false })
    ))
  )
)

(define-public (add-protected-content (content-id (string-ascii 64)) (required-tier uint))
  (let
    (
      (creator tx-sender)
    )
    (asserts! (is-some (map-get? creators creator)) err-unauthorized)
    (ok (map-set content-access
      { content-id: content-id, creator: creator }
      {
        required-tier: required-tier,
        created-at: stacks-block-height,
        access-count: u0
      }
    ))
  )
)

(define-public (toggle-auto-renew (creator principal))
  (let
    (
      (subscriber tx-sender)
      (subscription (unwrap! (map-get? subscriptions { subscriber: subscriber, creator: creator }) err-not-found))
    )
    (ok (map-set subscriptions
      { subscriber: subscriber, creator: creator }
      (merge subscription { auto-renew: (not (get auto-renew subscription)) })
    ))
  )
)

(define-public (deactivate-tier (tier-id uint))
  (let
    (
      (creator tx-sender)
      (tier (unwrap! (map-get? membership-tiers { creator: creator, tier-id: tier-id }) err-not-found))
    )
    (ok (map-set membership-tiers
      { creator: creator, tier-id: tier-id }
      (merge tier { active: false })
    ))
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount) ;; Max 10% fee
    (ok (var-set platform-fee-percentage new-fee))
  )
)

;; title: subscription-manager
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

