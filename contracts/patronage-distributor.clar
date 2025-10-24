;; patronage-distributor
;; Processes payments and distributes revenue to creators with minimal fees

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-insufficient-funds (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-already-exists (err u205))
(define-constant err-invalid-split (err u206))
(define-constant err-milestone-not-reached (err u207))

;; Data Variables
(define-data-var payment-id-nonce uint u0)
(define-data-var bundle-id-nonce uint u0)
(define-data-var project-id-nonce uint u0)
(define-data-var platform-fee uint u5) ;; 5% platform fee

;; Data Maps

;; Creator earnings tracker
(define-map creator-earnings
  principal
  {
    total-earned: uint,
    total-tips: uint,
    total-subscriptions: uint,
    total-withdrawn: uint,
    pending-balance: uint,
    last-withdrawal: uint
  }
)

;; Payment history
(define-map payments
  { payment-id: uint }
  {
    from: principal,
    to: principal,
    amount: uint,
    payment-type: (string-ascii 20),
    timestamp: uint,
    metadata: (string-ascii 100)
  }
)

;; Multi-creator bundles
(define-map creator-bundles
  { bundle-id: uint }
  {
    name: (string-ascii 50),
    creators: (list 10 principal),
    total-price: uint,
    subscriber-count: uint,
    active: bool,
    created-at: uint
  }
)

;; Revenue split configuration for bundles
(define-map bundle-splits
  { bundle-id: uint, creator: principal }
  {
    split-percentage: uint,
    total-earned: uint
  }
)

;; Project funding goals
(define-map creator-projects
  { project-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    goal-amount: uint,
    current-amount: uint,
    backers: uint,
    deadline: uint,
    completed: bool,
    funded: bool
  }
)

;; Collaboration revenue sharing
(define-map collaborations
  { collab-id: (string-ascii 64) }
  {
    creators: (list 5 principal),
    split-percentages: (list 5 uint),
    total-revenue: uint,
    active: bool
  }
)

;; Tip tracking for live streams
(define-map live-stream-tips
  { stream-id: (string-ascii 64), creator: principal }
  {
    total-tips: uint,
    tip-count: uint,
    largest-tip: uint,
    started-at: uint
  }
)

;; Read-only functions

(define-read-only (get-creator-earnings (creator principal))
  (map-get? creator-earnings creator)
)

(define-read-only (get-payment-info (payment-id uint))
  (map-get? payments { payment-id: payment-id })
)

(define-read-only (get-bundle-info (bundle-id uint))
  (map-get? creator-bundles { bundle-id: bundle-id })
)

(define-read-only (get-bundle-split (bundle-id uint) (creator principal))
  (map-get? bundle-splits { bundle-id: bundle-id, creator: creator })
)

(define-read-only (get-project-info (project-id uint))
  (map-get? creator-projects { project-id: project-id })
)

(define-read-only (get-stream-tips (stream-id (string-ascii 64)) (creator principal))
  (map-get? live-stream-tips { stream-id: stream-id, creator: creator })
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee)) u100)
)

(define-read-only (calculate-creator-revenue (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-read-only (get-platform-fee-rate)
  (var-get platform-fee)
)

;; Private functions

(define-private (record-payment (from principal) (to principal) (amount uint) (payment-type (string-ascii 20)) (metadata (string-ascii 100)))
  (let
    (
      (payment-id (var-get payment-id-nonce))
    )
    (map-set payments
      { payment-id: payment-id }
      {
        from: from,
        to: to,
        amount: amount,
        payment-type: payment-type,
        timestamp: stacks-block-height,
        metadata: metadata
      }
    )
    (var-set payment-id-nonce (+ payment-id u1))
    payment-id
  )
)

(define-public (update-creator-earnings (creator principal) (amount uint) (earning-type (string-ascii 20)))
  (let
    (
      (current-earnings (default-to
        { total-earned: u0, total-tips: u0, total-subscriptions: u0, total-withdrawn: u0, pending-balance: u0, last-withdrawal: u0 }
        (map-get? creator-earnings creator)
      ))
      (creator-share (calculate-creator-revenue amount))
    )
    (begin
      (if (is-eq earning-type "tip")
        (map-set creator-earnings creator
          (merge current-earnings {
            total-earned: (+ (get total-earned current-earnings) creator-share),
            total-tips: (+ (get total-tips current-earnings) creator-share),
            pending-balance: (+ (get pending-balance current-earnings) creator-share)
          })
        )
        (map-set creator-earnings creator
          (merge current-earnings {
            total-earned: (+ (get total-earned current-earnings) creator-share),
            total-subscriptions: (+ (get total-subscriptions current-earnings) creator-share),
            pending-balance: (+ (get pending-balance current-earnings) creator-share)
          })
        )
      )
      (ok creator-share)
    )
  )
)

;; Public functions

(define-public (send-tip (creator principal) (amount uint) (stream-id (string-ascii 64)))
  (let
    (
      (tipper tx-sender)
      (stream-data (default-to
        { total-tips: u0, tip-count: u0, largest-tip: u0, started-at: stacks-block-height }
        (map-get? live-stream-tips { stream-id: stream-id, creator: creator })
      ))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (unwrap! (update-creator-earnings creator amount "tip") err-invalid-amount)
    (map-set live-stream-tips
      { stream-id: stream-id, creator: creator }
      {
        total-tips: (+ (get total-tips stream-data) amount),
        tip-count: (+ (get tip-count stream-data) u1),
        largest-tip: (if (> amount (get largest-tip stream-data)) amount (get largest-tip stream-data)),
        started-at: (get started-at stream-data)
      }
    )
    (record-payment tipper creator amount "tip" stream-id)
    (ok true)
  )
)

(define-public (process-subscription-payment (creator principal) (amount uint) (subscription-id (string-ascii 64)))
  (let
    (
      (subscriber tx-sender)
    )
    (asserts! (> amount u0) err-invalid-amount)
    (unwrap! (update-creator-earnings creator amount "subscription") err-invalid-amount)
    (record-payment subscriber creator amount "subscription" subscription-id)
    (ok true)
  )
)

(define-public (create-creator-bundle (name (string-ascii 50)) (creators (list 10 principal)) (total-price uint) (split-percentages (list 10 uint)))
  (let
    (
      (bundle-id (var-get bundle-id-nonce))
    )
    (asserts! (> total-price u0) err-invalid-amount)
    (asserts! (is-eq (len creators) (len split-percentages)) err-invalid-split)
    (map-set creator-bundles
      { bundle-id: bundle-id }
      {
        name: name,
        creators: creators,
        total-price: total-price,
        subscriber-count: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    (var-set bundle-id-nonce (+ bundle-id u1))
    (ok bundle-id)
  )
)

(define-public (distribute-bundle-payment (bundle-id uint) (amount uint))
  (let
    (
      (subscriber tx-sender)
      (bundle (unwrap! (map-get? creator-bundles { bundle-id: bundle-id }) err-not-found))
    )
    (asserts! (get active bundle) err-not-found)
    (asserts! (>= amount (get total-price bundle)) err-insufficient-funds)
    (ok true)
  )
)

(define-public (create-project (title (string-ascii 100)) (goal-amount uint) (deadline uint))
  (let
    (
      (creator tx-sender)
      (project-id (var-get project-id-nonce))
    )
    (asserts! (> goal-amount u0) err-invalid-amount)
    (asserts! (> deadline stacks-block-height) err-invalid-amount)
    (map-set creator-projects
      { project-id: project-id }
      {
        creator: creator,
        title: title,
        goal-amount: goal-amount,
        current-amount: u0,
        backers: u0,
        deadline: deadline,
        completed: false,
        funded: false
      }
    )
    (var-set project-id-nonce (+ project-id u1))
    (ok project-id)
  )
)

(define-public (back-project (project-id uint) (amount uint))
  (let
    (
      (backer tx-sender)
      (project (unwrap! (map-get? creator-projects { project-id: project-id }) err-not-found))
      (new-amount (+ (get current-amount project) amount))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (get completed project)) err-not-found)
    (asserts! (< stacks-block-height (get deadline project)) err-not-found)
    (unwrap! (update-creator-earnings (get creator project) amount "project-backing") err-invalid-amount)
    (map-set creator-projects
      { project-id: project-id }
      (merge project {
        current-amount: new-amount,
        backers: (+ (get backers project) u1),
        funded: (>= new-amount (get goal-amount project))
      })
    )
    (record-payment backer (get creator project) amount "project-backing" "")
    (ok true)
  )
)

(define-public (withdraw-earnings (amount uint))
  (let
    (
      (creator tx-sender)
      (earnings (unwrap! (map-get? creator-earnings creator) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get pending-balance earnings) amount) err-insufficient-funds)
    (map-set creator-earnings creator
      (merge earnings {
        pending-balance: (- (get pending-balance earnings) amount),
        total-withdrawn: (+ (get total-withdrawn earnings) amount),
        last-withdrawal: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (setup-collaboration (collab-id (string-ascii 64)) (creators (list 5 principal)) (split-percentages (list 5 uint)))
  (let
    (
      (initiator tx-sender)
    )
    (asserts! (is-eq (len creators) (len split-percentages)) err-invalid-split)
    (asserts! (is-none (map-get? collaborations { collab-id: collab-id })) err-already-exists)
    (map-set collaborations
      { collab-id: collab-id }
      {
        creators: creators,
        split-percentages: split-percentages,
        total-revenue: u0,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (distribute-collaboration-revenue (collab-id (string-ascii 64)) (amount uint))
  (let
    (
      (collaboration (unwrap! (map-get? collaborations { collab-id: collab-id }) err-not-found))
    )
    (asserts! (get active collaboration) err-not-found)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set collaborations
      { collab-id: collab-id }
      (merge collaboration { total-revenue: (+ (get total-revenue collaboration) amount) })
    )
    (ok true)
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount)
    (ok (var-set platform-fee new-fee))
  )
)

(define-public (complete-project (project-id uint))
  (let
    (
      (creator tx-sender)
      (project (unwrap! (map-get? creator-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq creator (get creator project)) err-unauthorized)
    (asserts! (get funded project) err-milestone-not-reached)
    (ok (map-set creator-projects
      { project-id: project-id }
      (merge project { completed: true })
    ))
  )
)

;; title: patronage-distributor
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

