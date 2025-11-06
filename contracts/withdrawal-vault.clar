;; title: withdrawal-vault
;; version: 1.0.0
;; summary: Allows instant claims of accrued balance with automated tax deductions
;; description: Handles employee withdrawals with automatic tax withholding and balance management

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-insufficient-balance (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-withdrawal-failed (err u204))
(define-constant err-invalid-tax-rate (err u205))
(define-constant err-not-found (err u206))
(define-constant default-tax-rate u15) ;; 15% default tax rate
(define-constant max-tax-rate u50) ;; Maximum 50% tax rate
(define-constant basis-points u100) ;; For percentage calculations

;; data vars
(define-data-var withdrawal-nonce uint u0)
(define-data-var vault-balance uint u0)
(define-data-var total-tax-collected uint u0)

;; data maps
(define-map employee-tax-rates
  { employee: principal }
  { tax-rate: uint }
)

(define-map withdrawal-history
  { withdrawal-id: uint }
  {
    employee: principal,
    gross-amount: uint,
    tax-amount: uint,
    net-amount: uint,
    timestamp: uint,
    stream-id: uint
  }
)

(define-map employee-total-withdrawn
  { employee: principal }
  { total-gross: uint, total-net: uint, total-tax: uint }
)

(define-map vault-deposits
  { employer: principal }
  { total-deposited: uint, available-balance: uint }
)

;; public functions

(define-public (deposit-funds (amount uint))
  (let
    (
      (current-deposit (default-to 
        { total-deposited: u0, available-balance: u0 }
        (map-get? vault-deposits { employer: tx-sender })))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Update employer deposits
    (map-set vault-deposits
      { employer: tx-sender }
      {
        total-deposited: (+ (get total-deposited current-deposit) amount),
        available-balance: (+ (get available-balance current-deposit) amount)
      }
    )
    
    ;; Update vault balance
    (var-set vault-balance (+ (var-get vault-balance) amount))
    
    (ok true)
  )
)

(define-public (withdraw-accrued 
  (stream-id uint)
  (gross-amount uint))
  (let
    (
      (withdrawal-id (+ (var-get withdrawal-nonce) u1))
      (tax-rate (get-employee-tax-rate tx-sender))
      (tax-amount (/ (* gross-amount tax-rate) basis-points))
      (net-amount (- gross-amount tax-amount))
      (employee-totals (default-to 
        { total-gross: u0, total-net: u0, total-tax: u0 }
        (map-get? employee-total-withdrawn { employee: tx-sender })))
    )
    ;; Validate amount
    (asserts! (> gross-amount u0) err-invalid-amount)
    (asserts! (<= gross-amount (var-get vault-balance)) err-insufficient-balance)
    
    ;; Record withdrawal
    (map-set withdrawal-history
      { withdrawal-id: withdrawal-id }
      {
        employee: tx-sender,
        gross-amount: gross-amount,
        tax-amount: tax-amount,
        net-amount: net-amount,
        timestamp: stacks-block-height,
        stream-id: stream-id
      }
    )
    
    ;; Update employee totals
    (map-set employee-total-withdrawn
      { employee: tx-sender }
      {
        total-gross: (+ (get total-gross employee-totals) gross-amount),
        total-net: (+ (get total-net employee-totals) net-amount),
        total-tax: (+ (get total-tax employee-totals) tax-amount)
      }
    )
    
    ;; Update vault balance and tax collected
    (var-set vault-balance (- (var-get vault-balance) gross-amount))
    (var-set total-tax-collected (+ (var-get total-tax-collected) tax-amount))
    
    ;; Increment withdrawal nonce
    (var-set withdrawal-nonce withdrawal-id)
    
    (ok { 
      withdrawal-id: withdrawal-id,
      net-amount: net-amount,
      tax-amount: tax-amount
    })
  )
)

(define-public (set-employee-tax-rate (employee principal) (tax-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= tax-rate max-tax-rate) err-invalid-tax-rate)
    
    (map-set employee-tax-rates
      { employee: employee }
      { tax-rate: tax-rate }
    )
    
    (ok true)
  )
)

(define-public (update-default-tax-rate (employee principal))
  (begin
    ;; Employee can opt into default rate
    (asserts! (is-eq tx-sender employee) err-unauthorized)
    
    (map-set employee-tax-rates
      { employee: employee }
      { tax-rate: default-tax-rate }
    )
    
    (ok true)
  )
)

(define-public (batch-withdraw (stream-ids (list 10 uint)) (amounts (list 10 uint)))
  (let
    (
      (total-gross (fold + amounts u0))
      (tax-rate (get-employee-tax-rate tx-sender))
      (total-tax (/ (* total-gross tax-rate) basis-points))
      (total-net (- total-gross total-tax))
    )
    (asserts! (> total-gross u0) err-invalid-amount)
    (asserts! (<= total-gross (var-get vault-balance)) err-insufficient-balance)
    
    ;; Update vault and totals
    (var-set vault-balance (- (var-get vault-balance) total-gross))
    (var-set total-tax-collected (+ (var-get total-tax-collected) total-tax))
    
    (ok { 
      total-net: total-net,
      total-tax: total-tax,
      streams-processed: (len stream-ids)
    })
  )
)

(define-public (withdraw-collected-taxes (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-tax-collected)) err-insufficient-balance)
    
    (var-set total-tax-collected (- (var-get total-tax-collected) amount))
    
    (ok true)
  )
)

;; read only functions

(define-read-only (get-employee-tax-rate (employee principal))
  (default-to 
    default-tax-rate
    (get tax-rate (map-get? employee-tax-rates { employee: employee }))
  )
)

(define-read-only (calculate-net-withdrawal (gross-amount uint) (employee principal))
  (let
    (
      (tax-rate (get-employee-tax-rate employee))
      (tax-amount (/ (* gross-amount tax-rate) basis-points))
      (net-amount (- gross-amount tax-amount))
    )
    (ok {
      gross: gross-amount,
      tax: tax-amount,
      net: net-amount,
      tax-rate: tax-rate
    })
  )
)

(define-read-only (get-withdrawal-details (withdrawal-id uint))
  (map-get? withdrawal-history { withdrawal-id: withdrawal-id })
)

(define-read-only (get-employee-withdrawal-summary (employee principal))
  (default-to 
    { total-gross: u0, total-net: u0, total-tax: u0 }
    (map-get? employee-total-withdrawn { employee: employee })
  )
)

(define-read-only (get-vault-balance)
  (ok (var-get vault-balance))
)

(define-read-only (get-total-tax-collected)
  (ok (var-get total-tax-collected))
)

(define-read-only (get-employer-deposit-info (employer principal))
  (default-to 
    { total-deposited: u0, available-balance: u0 }
    (map-get? vault-deposits { employer: employer })
  )
)

(define-read-only (get-withdrawal-count)
  (ok (var-get withdrawal-nonce))
)

;; private functions

(define-private (calculate-tax (amount uint) (rate uint))
  (/ (* amount rate) basis-points)
)

(define-private (validate-withdrawal-eligibility (employee principal) (amount uint))
  (and 
    (> amount u0)
    (<= amount (var-get vault-balance))
  )
)

