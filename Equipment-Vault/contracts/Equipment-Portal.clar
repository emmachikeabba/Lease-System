;; Decentralized Equipment Lease Marketplace Smart Contract
;; This smart contract enables peer-to-peer equipment leasing with tokenized lease rights.
;; Features include automated payments, maintenance tracking, lease transfers via NFTs,
;; and comprehensive equipment registry management on the Stacks blockchain.

;; Error codes for various failure scenarios
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-LEASE-EXPIRED (err u105))
(define-constant ERR-LEASE-INACTIVE (err u106))
(define-constant ERR-INVALID-DURATION (err u107))
(define-constant ERR-EQUIPMENT-UNAVAILABLE (err u108))
(define-constant ERR-PAYMENT-FAILED (err u109))
(define-constant ERR-INVALID-PRINCIPAL (err u110))
(define-constant ERR-MAINTENANCE-REQUIRED (err u111))
(define-constant ERR-INVALID-INPUT (err u112))

;; Equipment category classifications
(define-constant CATEGORY-CONSTRUCTION "construction")
(define-constant CATEGORY-MEDICAL "medical")
(define-constant CATEGORY-INDUSTRIAL "industrial")
(define-constant CATEGORY-TECHNOLOGY "technology")
(define-constant CATEGORY-AUTOMOTIVE "automotive")

;; Equipment condition ratings
(define-constant CONDITION-NEW "new")
(define-constant CONDITION-EXCELLENT "excellent")
(define-constant CONDITION-GOOD "good")
(define-constant CONDITION-FAIR "fair")

;; Payment type classifications
(define-constant PAYMENT-TYPE-MONTHLY "monthly")
(define-constant PAYMENT-TYPE-DEPOSIT "deposit")
(define-constant PAYMENT-TYPE-PENALTY "penalty")
(define-constant PAYMENT-TYPE-MAINTENANCE "maintenance")

;; Blockchain timing constants (in blocks)
(define-constant BLOCKS-PER-MONTH u4320)
(define-constant BLOCKS-PER-QUARTER u8640)

;; Platform fee configuration (in basis points, max 10%)
(define-constant MAX-PLATFORM-FEE u1000)
(define-constant BASIS-POINTS-DIVISOR u10000)

;; Administrative state variables
(define-data-var contract-owner principal tx-sender)
(define-data-var platform-fee-rate uint u250)
(define-data-var is-paused bool false)

;; Global entity counters
(define-data-var equipment-counter uint u0)
(define-data-var lease-counter uint u0)
(define-data-var payment-counter uint u0)
(define-data-var maintenance-counter uint u0)

;; Equipment registry storing all registered equipment details
(define-map equipment-registry
  { equipment-id: uint }
  {
    name: (string-ascii 256),
    description: (string-ascii 512),
    owner: principal,
    value-estimate: uint,
    category: (string-ascii 64),
    condition: (string-ascii 32),
    is-available: bool,
    maintenance-due-block: uint,
    registered-at-block: uint
  }
)

;; Lease agreement registry with complete lease terms
(define-map lease-registry
  { lease-id: uint }
  {
    equipment-id: uint,
    lessor: principal,
    lessee: principal,
    start-block: uint,
    end-block: uint,
    monthly-rate: uint,
    security-deposit: uint,
    is-active: bool,
    total-paid: uint,
    payment-due-block: uint,
    created-at-block: uint
  }
)

;; NFT token representing transferable lease rights
(define-non-fungible-token lease-token uint)

;; Payment history tracking all financial transactions
(define-map payment-history
  { lease-id: uint, payment-id: uint }
  {
    amount: uint,
    paid-at-block: uint,
    payment-type: (string-ascii 32),
    payer: principal
  }
)

;; Maintenance log tracking equipment service history
(define-map maintenance-log
  { equipment-id: uint, maintenance-id: uint }
  {
    service-type: (string-ascii 64),
    cost: uint,
    performed-by: principal,
    completed-at-block: uint,
    notes: (string-ascii 256)
  }
)

;; Validates that equipment category is one of the predefined types
(define-private (is-valid-category (category (string-ascii 64)))
  (or (is-eq category CATEGORY-CONSTRUCTION)
      (is-eq category CATEGORY-MEDICAL)
      (is-eq category CATEGORY-INDUSTRIAL)
      (is-eq category CATEGORY-TECHNOLOGY)
      (is-eq category CATEGORY-AUTOMOTIVE))
)

;; Validates that equipment condition is one of the predefined ratings
(define-private (is-valid-condition (condition (string-ascii 32)))
  (or (is-eq condition CONDITION-NEW)
      (is-eq condition CONDITION-EXCELLENT)
      (is-eq condition CONDITION-GOOD)
      (is-eq condition CONDITION-FAIR))
)

;; Validates that payment type is one of the predefined types
(define-private (is-valid-payment-type (payment-type (string-ascii 32)))
  (or (is-eq payment-type PAYMENT-TYPE-MONTHLY)
      (is-eq payment-type PAYMENT-TYPE-DEPOSIT)
      (is-eq payment-type PAYMENT-TYPE-PENALTY)
      (is-eq payment-type PAYMENT-TYPE-MAINTENANCE))
)

;; Checks if equipment ID exists in the registry
(define-private (is-valid-equipment-id (equipment-id uint))
  (and (> equipment-id u0) 
       (<= equipment-id (var-get equipment-counter)))
)

;; Checks if lease ID exists in the registry
(define-private (is-valid-lease-id (lease-id uint))
  (and (> lease-id u0) 
       (<= lease-id (var-get lease-counter)))
)

;; Validates that a string is not empty (standard length)
(define-private (is-non-empty-string (input (string-ascii 256)))
  (> (len input) u0)
)

;; Validates that a long string is not empty
(define-private (is-non-empty-long-string (input (string-ascii 512)))
  (> (len input) u0)
)

;; Validates that a medium string is not empty
(define-private (is-non-empty-medium-string (input (string-ascii 64)))
  (> (len input) u0)
)

;; Checks if caller is the contract administrator
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Checks if the marketplace is currently operational
(define-private (is-marketplace-active)
  (not (var-get is-paused))
)

;; Register new equipment for leasing on the marketplace
(define-public (register-equipment (name (string-ascii 256)) 
                                   (description (string-ascii 512))
                                   (value uint)
                                   (category (string-ascii 64))
                                   (condition (string-ascii 32)))
  (let ((new-id (+ (var-get equipment-counter) u1)))
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> value u0) ERR-INVALID-AMOUNT)
    (asserts! (is-non-empty-string name) ERR-INVALID-INPUT)
    (asserts! (is-non-empty-long-string description) ERR-INVALID-INPUT)
    (asserts! (is-valid-category category) ERR-INVALID-INPUT)
    (asserts! (is-valid-condition condition) ERR-INVALID-INPUT)
    
    (map-set equipment-registry
      { equipment-id: new-id }
      {
        name: name,
        description: description,
        owner: tx-sender,
        value-estimate: value,
        category: category,
        condition: condition,
        is-available: true,
        maintenance-due-block: (+ block-height BLOCKS-PER-QUARTER),
        registered-at-block: block-height
      }
    )
    
    (var-set equipment-counter new-id)
    (ok new-id)
  )
)

;; Update equipment availability status (owner only)
(define-public (set-equipment-availability (equipment-id uint) (available bool))
  (let ((equipment (unwrap! (map-get? equipment-registry { equipment-id: equipment-id }) ERR-NOT-FOUND)))
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-equipment-id equipment-id) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender (get owner equipment)) ERR-UNAUTHORIZED-ACCESS)
    
    (map-set equipment-registry
      { equipment-id: equipment-id }
      (merge equipment { is-available: available })
    )
    (ok true)
  )
)

;; Create a new lease agreement for equipment
(define-public (create-lease (equipment-id uint)
                             (lessee principal)
                             (duration uint)
                             (monthly-rate uint)
                             (deposit uint))
  (let (
    (equipment (unwrap! (map-get? equipment-registry { equipment-id: equipment-id }) ERR-NOT-FOUND))
    (new-lease-id (+ (var-get lease-counter) u1))
  )
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-equipment-id equipment-id) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender (get owner equipment)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-available equipment) ERR-EQUIPMENT-UNAVAILABLE)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    (asserts! (> monthly-rate u0) ERR-INVALID-AMOUNT)
    (asserts! (>= deposit u0) ERR-INVALID-AMOUNT)
    (asserts! (is-standard lessee) ERR-INVALID-PRINCIPAL)
    
    (map-set lease-registry
      { lease-id: new-lease-id }
      {
        equipment-id: equipment-id,
        lessor: tx-sender,
        lessee: lessee,
        start-block: block-height,
        end-block: (+ block-height duration),
        monthly-rate: monthly-rate,
        security-deposit: deposit,
        is-active: false,
        total-paid: u0,
        payment-due-block: (+ block-height BLOCKS-PER-MONTH),
        created-at-block: block-height
      }
    )
    
    (map-set equipment-registry
      { equipment-id: equipment-id }
      (merge equipment { is-available: false })
    )
    
    (try! (nft-mint? lease-token new-lease-id lessee))
    
    (var-set lease-counter new-lease-id)
    (ok new-lease-id)
  )
)

;; Process a payment for an active lease
(define-public (make-payment (lease-id uint) (payment-type (string-ascii 32)))
  (let (
    (lease (unwrap! (map-get? lease-registry { lease-id: lease-id }) ERR-NOT-FOUND))
    (new-payment-id (+ (var-get payment-counter) u1))
    (payment-amount (if (is-eq payment-type PAYMENT-TYPE-DEPOSIT)
                        (get security-deposit lease)
                        (get monthly-rate lease)))
    (platform-fee (/ (* payment-amount (var-get platform-fee-rate)) BASIS-POINTS-DIVISOR))
    (lessor-amount (- payment-amount platform-fee))
  )
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-lease-id lease-id) ERR-INVALID-INPUT)
    (asserts! (is-valid-payment-type payment-type) ERR-INVALID-INPUT)
    (asserts! (or (is-eq tx-sender (get lessee lease)) 
                  (is-eq tx-sender (get lessor lease))) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= block-height (get end-block lease)) ERR-LEASE-EXPIRED)
    
    (try! (stx-transfer? lessor-amount tx-sender (get lessor lease)))
    
    (if (> platform-fee u0)
      (try! (stx-transfer? platform-fee tx-sender (var-get contract-owner)))
      true
    )
    
    (map-set payment-history
      { lease-id: lease-id, payment-id: new-payment-id }
      {
        amount: payment-amount,
        paid-at-block: block-height,
        payment-type: payment-type,
        payer: tx-sender
      }
    )
    
    (let ((updated-lease (merge lease {
      is-active: true,
      total-paid: (+ (get total-paid lease) payment-amount),
      payment-due-block: (if (is-eq payment-type PAYMENT-TYPE-MONTHLY)
                             (+ block-height BLOCKS-PER-MONTH)
                             (get payment-due-block lease))
    })))
      (map-set lease-registry { lease-id: lease-id } updated-lease)
    )
    
    (var-set payment-counter new-payment-id)
    (ok new-payment-id)
  )
)

;; Terminate an active lease agreement
(define-public (end-lease (lease-id uint))
  (let ((lease (unwrap! (map-get? lease-registry { lease-id: lease-id }) ERR-NOT-FOUND)))
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-lease-id lease-id) ERR-INVALID-INPUT)
    (asserts! (or (is-eq tx-sender (get lessor lease))
                  (is-eq tx-sender (get lessee lease))) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active lease) ERR-LEASE-INACTIVE)
    
    (map-set lease-registry
      { lease-id: lease-id }
      (merge lease { is-active: false })
    )
    
    (let ((equipment (unwrap! (map-get? equipment-registry { equipment-id: (get equipment-id lease) }) ERR-NOT-FOUND)))
      (map-set equipment-registry
        { equipment-id: (get equipment-id lease) }
        (merge equipment { is-available: true })
      )
    )
    
    (try! (nft-burn? lease-token lease-id (get lessee lease)))
    
    (ok true)
  )
)

;; Record maintenance service performed on equipment
(define-public (log-maintenance (equipment-id uint)
                                (service-type (string-ascii 64))
                                (cost uint)
                                (notes (string-ascii 256)))
  (let (
    (equipment (unwrap! (map-get? equipment-registry { equipment-id: equipment-id }) ERR-NOT-FOUND))
    (new-maintenance-id (+ (var-get maintenance-counter) u1))
  )
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-equipment-id equipment-id) ERR-INVALID-INPUT)
    (asserts! (is-non-empty-medium-string service-type) ERR-INVALID-INPUT)
    (asserts! (>= cost u0) ERR-INVALID-AMOUNT)
    (asserts! (is-non-empty-string notes) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender (get owner equipment)) ERR-UNAUTHORIZED-ACCESS)
    
    (map-set maintenance-log
      { equipment-id: equipment-id, maintenance-id: new-maintenance-id }
      {
        service-type: service-type,
        cost: cost,
        performed-by: tx-sender,
        completed-at-block: block-height,
        notes: notes
      }
    )
    
    (map-set equipment-registry
      { equipment-id: equipment-id }
      (merge equipment { maintenance-due-block: (+ block-height BLOCKS-PER-QUARTER) })
    )
    
    (var-set maintenance-counter new-maintenance-id)
    (ok new-maintenance-id)
  )
)

;; Transfer lease rights to a new lessee via NFT transfer
(define-public (transfer-lease (lease-id uint) (new-lessee principal))
  (let ((lease (unwrap! (map-get? lease-registry { lease-id: lease-id }) ERR-NOT-FOUND)))
    (asserts! (is-marketplace-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-lease-id lease-id) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender (get lessee lease)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active lease) ERR-LEASE-INACTIVE)
    (asserts! (is-standard new-lessee) ERR-INVALID-PRINCIPAL)
    
    (try! (nft-transfer? lease-token lease-id tx-sender new-lessee))
    
    (map-set lease-registry
      { lease-id: lease-id }
      (merge lease { lessee: new-lessee })
    )
    
    (ok true)
  )
)

;; Retrieve complete equipment details
(define-read-only (get-equipment (equipment-id uint))
  (map-get? equipment-registry { equipment-id: equipment-id })
)

;; Retrieve complete lease agreement details
(define-read-only (get-lease (lease-id uint))
  (map-get? lease-registry { lease-id: lease-id })
)

;; Retrieve specific payment transaction details
(define-read-only (get-payment (lease-id uint) (payment-id uint))
  (map-get? payment-history { lease-id: lease-id, payment-id: payment-id })
)

;; Retrieve specific maintenance record details
(define-read-only (get-maintenance (equipment-id uint) (maintenance-id uint))
  (map-get? maintenance-log { equipment-id: equipment-id, maintenance-id: maintenance-id })
)

;; Check if a lease payment is overdue
(define-read-only (is-payment-overdue (lease-id uint))
  (match (map-get? lease-registry { lease-id: lease-id })
    lease (and (get is-active lease) (> block-height (get payment-due-block lease)))
    false
  )
)

;; Check if equipment maintenance is due
(define-read-only (is-maintenance-due (equipment-id uint))
  (match (map-get? equipment-registry { equipment-id: equipment-id })
    equipment (>= block-height (get maintenance-due-block equipment))
    false
  )
)

;; Get the current holder of lease rights token
(define-read-only (get-lease-token-owner (lease-id uint))
  (nft-get-owner? lease-token lease-id)
)

;; Get total number of registered equipment
(define-read-only (get-equipment-count)
  (var-get equipment-counter)
)

;; Get total number of lease agreements
(define-read-only (get-lease-count)
  (var-get lease-counter)
)

;; Transfer contract ownership to a new administrator
(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-standard new-owner) ERR-INVALID-PRINCIPAL)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Update platform fee rate (max 10%)
(define-public (set-platform-fee (new-rate uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-rate MAX-PLATFORM-FEE) ERR-INVALID-AMOUNT)
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

;; Toggle marketplace pause state for emergency situations
(define-public (toggle-pause)
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-paused (not (var-get is-paused)))
    (ok (var-get is-paused))
  )
)

;; Emergency withdrawal of contract funds (only when paused)
(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (var-get is-paused) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount (as-contract tx-sender) (var-get contract-owner)))
    (ok true)
  )
)