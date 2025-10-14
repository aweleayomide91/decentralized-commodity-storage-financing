;; Commodity Storage Finance Contract
;; Provides financing against stored commodity collateral with automated
;; quality verification, inventory tracking, and price-based optimization

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u402))
(define-constant ERR-INVALID-COMMODITY (err u403))
(define-constant ERR-STORAGE-NOT-FOUND (err u404))
(define-constant ERR-LOAN-NOT-FOUND (err u405))
(define-constant ERR-INVALID-AMOUNT (err u406))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u407))
(define-constant ERR-QUALITY-BELOW-THRESHOLD (err u408))
(define-constant ERR-LOAN-ALREADY-EXISTS (err u409))
(define-constant ERR-MARGIN-CALL-REQUIRED (err u410))
(define-constant ERR-STORAGE-CAPACITY-EXCEEDED (err u411))

;; Data Variables
(define-data-var next-storage-id uint u1)
(define-data-var next-loan-id uint u1)
(define-data-var next-quality-check-id uint u1)
(define-data-var platform-fee-percentage uint u200) ;; 2% platform fee
(define-data-var min-quality-score uint u70) ;; Minimum quality score for financing
(define-data-var max-loan-to-value uint u75) ;; Maximum 75% LTV ratio

;; Data Maps
;; Storage Facilities Registry
(define-map storage-facilities
  { storage-id: uint }
  {
    name: (string-ascii 64),
    location: (string-ascii 64),
    owner: principal,
    total-capacity: uint,
    available-capacity: uint,
    facility-type: (string-ascii 32),
    certifications: (string-ascii 128),
    is-active: bool,
    created-at: uint
  }
)

;; Commodity Inventory
(define-map commodity-inventory
  { storage-id: uint, commodity-id: uint }
  {
    commodity-type: (string-ascii 32),
    quantity: uint,
    unit: (string-ascii 16),
    owner: principal,
    quality-score: uint,
    storage-cost-per-day: uint,
    market-price-per-unit: uint,
    stored-at: uint,
    last-quality-check: uint,
    is-financed: bool
  }
)

;; Financing Loans
(define-map commodity-loans
  { loan-id: uint }
  {
    borrower: principal,
    storage-id: uint,
    commodity-id: uint,
    loan-amount: uint,
    collateral-value: uint,
    interest-rate: uint,
    loan-to-value-ratio: uint,
    created-at: uint,
    maturity-date: uint,
    is-active: bool,
    total-interest-paid: uint,
    last-payment-date: uint
  }
)

;; Quality Verification Records
(define-map quality-checks
  { check-id: uint }
  {
    storage-id: uint,
    commodity-id: uint,
    inspector: principal,
    quality-score: uint,
    temperature: uint,
    humidity: uint,
    contamination-level: uint,
    check-date: uint,
    certification-hash: (string-ascii 64),
    is-verified: bool
  }
)

;; Price Feeds
(define-map commodity-prices
  { commodity-type: (string-ascii 32) }
  {
    current-price: uint,
    last-updated: uint,
    price-source: (string-ascii 32),
    volatility-index: uint
  }
)

;; Loan Payments
(define-map loan-payments
  { loan-id: uint, payment-id: uint }
  {
    payment-amount: uint,
    interest-portion: uint,
    principal-portion: uint,
    payment-date: uint,
    remaining-balance: uint
  }
)

;; Risk Assessment
(define-map risk-assessments
  { storage-id: uint, commodity-id: uint }
  {
    credit-score: uint,
    price-volatility-risk: uint,
    quality-degradation-risk: uint,
    storage-facility-risk: uint,
    overall-risk-score: uint,
    last-assessment: uint
  }
)

;; Insurance Policies
(define-map insurance-policies
  { policy-id: uint }
  {
    storage-id: uint,
    commodity-id: uint,
    coverage-amount: uint,
    premium-rate: uint,
    policy-type: (string-ascii 32),
    start-date: uint,
    end-date: uint,
    is-active: bool
  }
)

;; Private Functions
(define-private (calculate-loan-amount (collateral-value uint) (ltv-ratio uint))
  (/ (* collateral-value ltv-ratio) u100)
)

(define-private (calculate-interest (principal uint) (rate uint) (days uint))
  (/ (* (* principal rate) days) (* u365 u10000)) ;; Annual rate in basis points
)

(define-private (get-commodity-value (commodity-type (string-ascii 32)) (quantity uint))
  (match (map-get? commodity-prices { commodity-type: commodity-type })
    price-data (* quantity (get current-price price-data))
    u0
  )
)

(define-private (assess-quality-risk (quality-score uint))
  (if (>= quality-score u90)
    u10  ;; Low risk
    (if (>= quality-score u75)
      u25  ;; Medium risk
      u50  ;; High risk
    )
  )
)

(define-private (calculate-interest-rate (base-rate uint) (risk-score uint))
  (+ base-rate (/ (* risk-score u50) u100)) ;; Add risk premium
)

(define-private (get-next-payment-id (loan-id uint))
  ;; Simplified implementation - in practice would track payment counters
  u1
)

;; Read-only Functions
(define-read-only (get-storage-facility (storage-id uint))
  (map-get? storage-facilities { storage-id: storage-id })
)

(define-read-only (get-commodity-inventory (storage-id uint) (commodity-id uint))
  (map-get? commodity-inventory { storage-id: storage-id, commodity-id: commodity-id })
)

(define-read-only (get-loan (loan-id uint))
  (map-get? commodity-loans { loan-id: loan-id })
)

(define-read-only (get-quality-check (check-id uint))
  (map-get? quality-checks { check-id: check-id })
)

(define-read-only (get-commodity-price (commodity-type (string-ascii 32)))
  (map-get? commodity-prices { commodity-type: commodity-type })
)

(define-read-only (get-loan-payment (loan-id uint) (payment-id uint))
  (map-get? loan-payments { loan-id: loan-id, payment-id: payment-id })
)

(define-read-only (get-risk-assessment (storage-id uint) (commodity-id uint))
  (map-get? risk-assessments { storage-id: storage-id, commodity-id: commodity-id })
)

(define-read-only (calculate-max-loan (storage-id uint) (commodity-id uint))
  (match (get-commodity-inventory storage-id commodity-id)
    inventory (let (
      (commodity-type (get commodity-type inventory))
      (quantity (get quantity inventory))
      (collateral-value (get-commodity-value commodity-type quantity))
      (max-loan (calculate-loan-amount collateral-value (var-get max-loan-to-value)))
    )
      (ok max-loan)
    )
    (err ERR-INVALID-COMMODITY)
  )
)

(define-read-only (get-storage-utilization (storage-id uint))
  (match (get-storage-facility storage-id)
    facility (let (
      (total-capacity (get total-capacity facility))
      (available-capacity (get available-capacity facility))
      (utilized-capacity (- total-capacity available-capacity))
      (utilization-rate (if (> total-capacity u0)
                          (/ (* utilized-capacity u100) total-capacity)
                          u0))
    )
      (ok {
        total-capacity: total-capacity,
        available-capacity: available-capacity,
        utilized-capacity: utilized-capacity,
        utilization-rate: utilization-rate
      })
    )
    (err ERR-STORAGE-NOT-FOUND)
  )
)

;; Public Functions

;; Register a new storage facility
(define-public (register-storage-facility
  (name (string-ascii 64))
  (location (string-ascii 64))
  (total-capacity uint)
  (facility-type (string-ascii 32))
  (certifications (string-ascii 128))
)
  (let (
    (storage-id (var-get next-storage-id))
    (facility-owner tx-sender)
  )
    (asserts! (> total-capacity u0) (err ERR-INVALID-AMOUNT))
    (asserts! (< (len name) u65) (err ERR-INVALID-AMOUNT))
    (asserts! (< (len location) u65) (err ERR-INVALID-AMOUNT))
    
    ;; Register the storage facility
    (map-set storage-facilities
      { storage-id: storage-id }
      {
        name: name,
        location: location,
        owner: facility-owner,
        total-capacity: total-capacity,
        available-capacity: total-capacity,
        facility-type: facility-type,
        certifications: certifications,
        is-active: true,
        created-at: block-height
      }
    )
    
    ;; Increment next storage ID
    (var-set next-storage-id (+ storage-id u1))
    
    (ok storage-id)
  )
)

;; Store commodity in facility
(define-public (store-commodity
  (storage-id uint)
  (commodity-id uint)
  (commodity-type (string-ascii 32))
  (quantity uint)
  (unit (string-ascii 16))
  (storage-cost-per-day uint)
)
  (let (
    (facility (unwrap! (get-storage-facility storage-id) (err ERR-STORAGE-NOT-FOUND)))
    (commodity-owner tx-sender)
  )
    (asserts! (is-eq (get owner facility) tx-sender) (err ERR-NOT-AUTHORIZED))
    (asserts! (get is-active facility) (err ERR-STORAGE-NOT-FOUND))
    (asserts! (> quantity u0) (err ERR-INVALID-AMOUNT))
    (asserts! (>= (get available-capacity facility) quantity) (err ERR-STORAGE-CAPACITY-EXCEEDED))
    
    ;; Store the commodity
    (map-set commodity-inventory
      { storage-id: storage-id, commodity-id: commodity-id }
      {
        commodity-type: commodity-type,
        quantity: quantity,
        unit: unit,
        owner: commodity-owner,
        quality-score: u80, ;; Initial quality score
        storage-cost-per-day: storage-cost-per-day,
        market-price-per-unit: u0, ;; To be updated with price feed
        stored-at: block-height,
        last-quality-check: block-height,
        is-financed: false
      }
    )
    
    ;; Update facility capacity
    (map-set storage-facilities
      { storage-id: storage-id }
      (merge facility {
        available-capacity: (- (get available-capacity facility) quantity)
      })
    )
    
    (ok true)
  )
)

;; Update commodity price feed
(define-public (update-commodity-price
  (commodity-type (string-ascii 32))
  (price uint)
  (price-source (string-ascii 32))
  (volatility-index uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-NOT-AUTHORIZED))
    (asserts! (> price u0) (err ERR-INVALID-AMOUNT))
    
    (map-set commodity-prices
      { commodity-type: commodity-type }
      {
        current-price: price,
        last-updated: block-height,
        price-source: price-source,
        volatility-index: volatility-index
      }
    )
    
    (ok true)
  )
)

;; Conduct quality verification
(define-public (conduct-quality-check
  (storage-id uint)
  (commodity-id uint)
  (quality-score uint)
  (temperature uint)
  (humidity uint)
  (contamination-level uint)
  (certification-hash (string-ascii 64))
)
  (let (
    (check-id (var-get next-quality-check-id))
    (inspector tx-sender)
    (inventory (unwrap! (get-commodity-inventory storage-id commodity-id)
                        (err ERR-INVALID-COMMODITY)))
  )
    (asserts! (<= quality-score u100) (err ERR-INVALID-AMOUNT))
    (asserts! (>= quality-score (var-get min-quality-score)) (err ERR-QUALITY-BELOW-THRESHOLD))
    
    ;; Record quality check
    (map-set quality-checks
      { check-id: check-id }
      {
        storage-id: storage-id,
        commodity-id: commodity-id,
        inspector: inspector,
        quality-score: quality-score,
        temperature: temperature,
        humidity: humidity,
        contamination-level: contamination-level,
        check-date: block-height,
        certification-hash: certification-hash,
        is-verified: true
      }
    )
    
    ;; Update commodity inventory with new quality score
    (map-set commodity-inventory
      { storage-id: storage-id, commodity-id: commodity-id }
      (merge inventory {
        quality-score: quality-score,
        last-quality-check: block-height
      })
    )
    
    ;; Increment next check ID
    (var-set next-quality-check-id (+ check-id u1))
    
    (ok check-id)
  )
)

;; Request financing against commodity collateral
(define-public (request-financing
  (storage-id uint)
  (commodity-id uint)
  (requested-amount uint)
  (loan-term-days uint)
)
  (let (
    (loan-id (var-get next-loan-id))
    (borrower tx-sender)
    (inventory (unwrap! (get-commodity-inventory storage-id commodity-id)
                        (err ERR-INVALID-COMMODITY)))
    (commodity-type (get commodity-type inventory))
    (quantity (get quantity inventory))
    (quality-score (get quality-score inventory))
    (collateral-value (get-commodity-value commodity-type quantity))
    (max-loan-amount (calculate-loan-amount collateral-value (var-get max-loan-to-value)))
    (base-interest-rate u800) ;; 8% base rate
    (risk-score (assess-quality-risk quality-score))
    (interest-rate (calculate-interest-rate base-interest-rate risk-score))
    (ltv-ratio (if (> collateral-value u0) 
                 (/ (* requested-amount u100) collateral-value) 
                 u0))
  )
    (asserts! (is-eq (get owner inventory) borrower) (err ERR-NOT-AUTHORIZED))
    (asserts! (not (get is-financed inventory)) (err ERR-LOAN-ALREADY-EXISTS))
    (asserts! (> requested-amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (<= requested-amount max-loan-amount) (err ERR-INSUFFICIENT-COLLATERAL))
    (asserts! (>= quality-score (var-get min-quality-score)) (err ERR-QUALITY-BELOW-THRESHOLD))
    (asserts! (> loan-term-days u0) (err ERR-INVALID-AMOUNT))
    
    ;; Create the loan
    (map-set commodity-loans
      { loan-id: loan-id }
      {
        borrower: borrower,
        storage-id: storage-id,
        commodity-id: commodity-id,
        loan-amount: requested-amount,
        collateral-value: collateral-value,
        interest-rate: interest-rate,
        loan-to-value-ratio: ltv-ratio,
        created-at: block-height,
        maturity-date: (+ block-height loan-term-days),
        is-active: true,
        total-interest-paid: u0,
        last-payment-date: block-height
      }
    )
    
    ;; Mark commodity as financed
    (map-set commodity-inventory
      { storage-id: storage-id, commodity-id: commodity-id }
      (merge inventory { is-financed: true })
    )
    
    ;; Transfer loan amount to borrower
    (unwrap! (stx-transfer? requested-amount CONTRACT-OWNER borrower)
             (err ERR-INSUFFICIENT-PAYMENT))
    
    ;; Increment next loan ID
    (var-set next-loan-id (+ loan-id u1))
    
    (ok loan-id)
  )
)

;; Make loan payment
(define-public (make-loan-payment (loan-id uint) (payment-amount uint))
  (let (
    (loan (unwrap! (get-loan loan-id) (err ERR-LOAN-NOT-FOUND)))
    (borrower (get borrower loan))
    (days-since-last-payment (- block-height (get last-payment-date loan)))
    (interest-due (calculate-interest (get loan-amount loan) 
                                    (get interest-rate loan) 
                                    days-since-last-payment))
    (principal-payment (if (> payment-amount interest-due)
                        (- payment-amount interest-due)
                        u0))
    (payment-id (get-next-payment-id loan-id))
  )
    (asserts! (is-eq tx-sender borrower) (err ERR-NOT-AUTHORIZED))
    (asserts! (get is-active loan) (err ERR-LOAN-NOT-FOUND))
    (asserts! (> payment-amount u0) (err ERR-INVALID-AMOUNT))
    
    ;; Transfer payment from borrower to contract
    (unwrap! (stx-transfer? payment-amount borrower CONTRACT-OWNER)
             (err ERR-INSUFFICIENT-PAYMENT))
    
    ;; Record payment
    (map-set loan-payments
      { loan-id: loan-id, payment-id: payment-id }
      {
        payment-amount: payment-amount,
        interest-portion: interest-due,
        principal-portion: principal-payment,
        payment-date: block-height,
        remaining-balance: (if (> (get loan-amount loan) principal-payment)
                            (- (get loan-amount loan) principal-payment)
                            u0)
      }
    )
    
    ;; Update loan record
    (map-set commodity-loans
      { loan-id: loan-id }
      (merge loan {
        total-interest-paid: (+ (get total-interest-paid loan) interest-due),
        last-payment-date: block-height
      })
    )
    
    (ok payment-id)
  )
)

;; Release commodity after loan repayment
(define-public (release-commodity (loan-id uint))
  (let (
    (loan (unwrap! (get-loan loan-id) (err ERR-LOAN-NOT-FOUND)))
    (borrower (get borrower loan))
    (storage-id (get storage-id loan))
    (commodity-id (get commodity-id loan))
    (inventory (unwrap! (get-commodity-inventory storage-id commodity-id)
                        (err ERR-INVALID-COMMODITY)))
  )
    (asserts! (is-eq tx-sender borrower) (err ERR-NOT-AUTHORIZED))
    ;; In a real implementation, would check if loan is fully repaid
    
    ;; Mark loan as inactive
    (map-set commodity-loans
      { loan-id: loan-id }
      (merge loan { is-active: false })
    )
    
    ;; Mark commodity as not financed
    (map-set commodity-inventory
      { storage-id: storage-id, commodity-id: commodity-id }
      (merge inventory { is-financed: false })
    )
    
    (ok true)
  )
)
