;; CloudCredits - Tokenized Cloud Infrastructure Invoices
;; A comprehensive smart contract for cloud providers to tokenize enterprise client invoices

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-paid (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-not-approved (err u105))
(define-constant err-already-approved (err u106))
(define-constant err-invoice-disputed (err u107))
(define-constant err-invalid-discount (err u108))
(define-constant err-cannot-transfer (err u109))
(define-constant err-provider-not-registered (err u110))

;; Data Variables
(define-data-var invoice-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)
(define-data-var total-volume uint u0)

;; SIP-010 Fungible Token Trait (for invoice tokens)
(define-fungible-token invoice-credit)

;; Data Maps
(define-map invoices
    uint
    {
        provider: principal,
        client: principal,
        amount: uint,
        remaining-amount: uint,
        service-description: (string-ascii 256),
        issue-date: uint,
        due-date: uint,
        paid: bool,
        approved: bool,
        disputed: bool,
        tokenized: bool,
        discount-percentage: uint,
        payment-date: (optional uint),
        invoice-hash: (buff 32)
    }
)

(define-map invoice-payments
    uint
    (list 20 {payer: principal, amount: uint, timestamp: uint})
)

(define-map provider-invoices
    principal
    (list 200 uint)
)

(define-map client-invoices
    principal
    (list 200 uint)
)

(define-map registered-providers
    principal
    {
        company-name: (string-ascii 100),
        registration-date: uint,
        total-invoices: uint,
        total-revenue: uint,
        active: bool
    }
)

(define-map invoice-transfers
    uint
    (list 10 {from: principal, to: principal, timestamp: uint})
)

(define-map invoice-disputes
    uint
    {
        raised-by: principal,
        reason: (string-ascii 500),
        timestamp: uint,
        resolved: bool
    }
)

(define-map early-payment-discounts
    principal
    uint ;; discount percentage in basis points
)

;; Read-only functions
(define-read-only (get-invoice (invoice-id uint))
    (map-get? invoices invoice-id)
)

(define-read-only (get-invoice-payments (invoice-id uint))
    (default-to (list) (map-get? invoice-payments invoice-id))
)

(define-read-only (get-provider-invoices (provider principal))
    (default-to (list) (map-get? provider-invoices provider))
)

(define-read-only (get-client-invoices (client principal))
    (default-to (list) (map-get? client-invoices client))
)

(define-read-only (get-invoice-nonce)
    (var-get invoice-nonce)
)

(define-read-only (get-provider-info (provider principal))
    (map-get? registered-providers provider)
)

(define-read-only (get-platform-fee-percentage)
    (var-get platform-fee-percentage)
)

(define-read-only (get-total-volume)
    (var-get total-volume)
)

(define-read-only (get-invoice-transfers (invoice-id uint))
    (default-to (list) (map-get? invoice-transfers invoice-id))
)

(define-read-only (get-dispute (invoice-id uint))
    (map-get? invoice-disputes invoice-id)
)

(define-read-only (calculate-payment-amount (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (base-amount (get remaining-amount invoice))
            (discount (get discount-percentage invoice))
        )
        (ok (- base-amount (/ (* base-amount discount) u10000)))
    )
)

(define-read-only (get-provider-stats (provider principal))
    (let
        (
            (provider-info (unwrap! (map-get? registered-providers provider) err-not-found))
        )
        (ok {
            total-invoices: (get total-invoices provider-info),
            total-revenue: (get total-revenue provider-info),
            active: (get active provider-info)
        })
    )
)

;; Private functions
(define-private (add-to-provider-list (provider principal) (invoice-id uint))
    (let
        (
            (current-list (default-to (list) (map-get? provider-invoices provider)))
        )
        (map-set provider-invoices provider (unwrap-panic (as-max-len? (append current-list invoice-id) u200)))
    )
)

(define-private (add-to-client-list (client principal) (invoice-id uint))
    (let
        (
            (current-list (default-to (list) (map-get? client-invoices client)))
        )
        (map-set client-invoices client (unwrap-panic (as-max-len? (append current-list invoice-id) u200)))
    )
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-private (update-provider-stats (provider principal) (amount uint))
    (let
        (
            (provider-info (unwrap-panic (map-get? registered-providers provider)))
            (new-total-invoices (+ (get total-invoices provider-info) u1))
            (new-total-revenue (+ (get total-revenue provider-info) amount))
        )
        (map-set registered-providers provider
            (merge provider-info {
                total-invoices: new-total-invoices,
                total-revenue: new-total-revenue
            })
        )
    )
)

;; Public functions - Provider Management
(define-public (register-provider (company-name (string-ascii 100)))
    (begin
        (map-set registered-providers tx-sender
            {
                company-name: company-name,
                registration-date: stacks-block-height,
                total-invoices: u0,
                total-revenue: u0,
                active: true
            }
        )
        (ok true)
    )
)

(define-public (deactivate-provider (provider principal))
    (let
        (
            (provider-info (unwrap! (map-get? registered-providers provider) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set registered-providers provider (merge provider-info { active: false }))
        (ok true)
    )
)

;; Public functions - Invoice Management
(define-public (create-invoice 
    (client principal)
    (amount uint)
    (service-description (string-ascii 256))
    (due-date uint)
    (invoice-hash (buff 32))
    (discount-percentage uint))
    (let
        (
            (invoice-id (var-get invoice-nonce))
            (provider-info (unwrap! (map-get? registered-providers tx-sender) err-provider-not-registered))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (get active provider-info) err-unauthorized)
        (asserts! (<= discount-percentage u1000) err-invalid-discount) ;; Max 10% discount
        
        (map-set invoices invoice-id
            {
                provider: tx-sender,
                client: client,
                amount: amount,
                remaining-amount: amount,
                service-description: service-description,
                issue-date: stacks-block-height,
                due-date: due-date,
                paid: false,
                approved: false,
                disputed: false,
                tokenized: true,
                discount-percentage: discount-percentage,
                payment-date: none,
                invoice-hash: invoice-hash
            }
        )
        
        (add-to-provider-list tx-sender invoice-id)
        (add-to-client-list client invoice-id)
        (update-provider-stats tx-sender amount)
        (var-set invoice-nonce (+ invoice-id u1))
        (ok invoice-id)
    )
)

(define-public (approve-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get client invoice)) err-unauthorized)
        (asserts! (not (get approved invoice)) err-already-approved)
        (map-set invoices invoice-id (merge invoice { approved: true }))
        (ok true)
    )
)

(define-public (pay-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (payment-amount (unwrap! (calculate-payment-amount invoice-id) err-invalid-amount))
            (platform-fee (calculate-platform-fee payment-amount))
            (provider-amount (- payment-amount platform-fee))
            (current-payments (default-to (list) (map-get? invoice-payments invoice-id)))
        )
        (asserts! (is-eq tx-sender (get client invoice)) err-unauthorized)
        (asserts! (not (get paid invoice)) err-already-paid)
        (asserts! (get approved invoice) err-not-approved)
        (asserts! (not (get disputed invoice)) err-invoice-disputed)
        
        ;; Transfer payment to provider
        (try! (stx-transfer? provider-amount tx-sender (get provider invoice)))
        
        ;; Transfer platform fee to contract owner
        (try! (stx-transfer? platform-fee tx-sender contract-owner))
        
        ;; Update invoice status
        (map-set invoices invoice-id 
            (merge invoice { 
                paid: true, 
                remaining-amount: u0,
                payment-date: (some stacks-block-height)
            })
        )
        
        ;; Record payment
        (map-set invoice-payments invoice-id
            (unwrap-panic (as-max-len? 
                (append current-payments {
                    payer: tx-sender,
                    amount: payment-amount,
                    timestamp: stacks-block-height
                })
                u20
            ))
        )
        
        ;; Update total volume
        (var-set total-volume (+ (var-get total-volume) payment-amount))
        
        (ok true)
    )
)

(define-public (partial-payment (invoice-id uint) (amount uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (current-payments (default-to (list) (map-get? invoice-payments invoice-id)))
            (platform-fee (calculate-platform-fee amount))
            (provider-amount (- amount platform-fee))
        )
        (asserts! (is-eq tx-sender (get client invoice)) err-unauthorized)
        (asserts! (not (get paid invoice)) err-already-paid)
        (asserts! (get approved invoice) err-not-approved)
        (asserts! (<= amount (get remaining-amount invoice)) err-invalid-amount)
        
        ;; Transfer payment to provider
        (try! (stx-transfer? provider-amount tx-sender (get provider invoice)))
        
        ;; Transfer platform fee
        (try! (stx-transfer? platform-fee tx-sender contract-owner))
        
        ;; Update remaining amount
        (let
            (
                (new-remaining (- (get remaining-amount invoice) amount))
                (is-fully-paid (is-eq new-remaining u0))
            )
            (map-set invoices invoice-id 
                (merge invoice { 
                    remaining-amount: new-remaining,
                    paid: is-fully-paid,
                    payment-date: (if is-fully-paid (some stacks-block-height) none)
                })
            )
        )
        
        ;; Record payment
        (map-set invoice-payments invoice-id
            (unwrap-panic (as-max-len? 
                (append current-payments {
                    payer: tx-sender,
                    amount: amount,
                    timestamp: stacks-block-height
                })
                u20
            ))
        )
        
        (var-set total-volume (+ (var-get total-volume) amount))
        (ok true)
    )
)

(define-public (transfer-invoice (invoice-id uint) (new-owner principal))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (current-transfers (default-to (list) (map-get? invoice-transfers invoice-id)))
        )
        (asserts! (is-eq tx-sender (get provider invoice)) err-unauthorized)
        (asserts! (not (get paid invoice)) err-cannot-transfer)
        
        ;; Update invoice provider
        (map-set invoices invoice-id (merge invoice { provider: new-owner }))
        
        ;; Record transfer
        (map-set invoice-transfers invoice-id
            (unwrap-panic (as-max-len?
                (append current-transfers {
                    from: tx-sender,
                    to: new-owner,
                    timestamp: stacks-block-height
                })
                u10
            ))
        )
        
        (ok true)
    )
)

(define-public (raise-dispute (invoice-id uint) (reason (string-ascii 500)))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! (or 
            (is-eq tx-sender (get client invoice))
            (is-eq tx-sender (get provider invoice))
        ) err-unauthorized)
        (asserts! (not (get paid invoice)) err-already-paid)
        
        (map-set invoices invoice-id (merge invoice { disputed: true }))
        (map-set invoice-disputes invoice-id
            {
                raised-by: tx-sender,
                reason: reason,
                timestamp: stacks-block-height,
                resolved: false
            }
        )
        (ok true)
    )
)

(define-public (resolve-dispute (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (dispute (unwrap! (map-get? invoice-disputes invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set invoices invoice-id (merge invoice { disputed: false }))
        (map-set invoice-disputes invoice-id (merge dispute { resolved: true }))
        (ok true)
    )
)

;; Admin functions
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

(define-public (mark-paid-offchain (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get provider invoice)) err-unauthorized)
        (asserts! (not (get paid invoice)) err-already-paid)
        (map-set invoices invoice-id 
            (merge invoice { 
                paid: true,
                remaining-amount: u0,
                payment-date: (some stacks-block-height)
            })
        )
        (ok true)
    )
)

;; Query functions
(define-read-only (is-invoice-overdue (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (ok (and 
            (> stacks-block-height (get due-date invoice))
            (not (get paid invoice))
        ))
    )
)

(define-read-only (get-invoice-status (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (ok {
            paid: (get paid invoice),
            approved: (get approved invoice),
            disputed: (get disputed invoice),
            overdue: (and 
                (> stacks-block-height (get due-date invoice))
                (not (get paid invoice))
            ),
            remaining-amount: (get remaining-amount invoice)
        })
    )
)