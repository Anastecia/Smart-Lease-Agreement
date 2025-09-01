;; smart-lease.clar
;; Manages a lease agreement with security deposit escrow and arbitration.

(define-constant CONTRACT_OWNER tx-sender)

;; --- Errors
(define-constant ERR_NOT_AUTHORIZED (err u301))
(define-constant ERR_LEASE_NOT_FOUND (err u302))
(define-constant ERR_INVALID_LEASE_STATUS (err u303))
(define-constant ERR_ALREADY_SIGNED (err u304))
(define-constant ERR_FUNDS_NOT_DEPOSITED (err u305))
(define-constant ERR_INCORRECT_DEPOSIT_AMOUNT (err u306))
(define-constant ERR_TERMINATION_NOT_AGREED (err u307))
(define-constant ERR_LEASE_NOT_TERMINATED (err u308))
(define-constant ERR_LEASE_IS_DISPUTED (err u309))
(define-constant ERR_LEASE_NOT_DISPUTED (err u310))
(define-constant ERR_ARBITER_ONLY (err u311))
(define-constant ERR_INVALID_SPLIT (err u312))
(define-constant ERR_INVALID_AMOUNT (err u313))
(define-constant ERR_INVALID_PRINCIPAL (err u314))
(define-constant ERR_SAME_PRINCIPAL (err u315))

;; --- Data
(define-data-var next-lease-id uint u0)

(define-map leases uint {
    landlord: principal,
    tenant: principal,
    arbiter: principal,
    rent-amount: uint,
    deposit-amount: uint,
    status: (string-ascii 12), ;; "pending", "active", "terminated", "disputed"
    tenant-signed: bool,
    landlord-termination-consent: bool,
    tenant-termination-consent: bool
})

;; Fixed: Use proper tuple syntax with named fields
(define-map rent-payments {lease-id: uint, payment-cycle: uint} bool)

;; --- Lease Management Functions ---

;; @desc Landlord creates a new lease agreement.
;; @param tenant: The tenant's principal.
;; @param arbiter: A neutral third-party for dispute resolution.
;; @param rent: Monthly rent amount.
;; @param deposit: Security deposit amount in microSTX.
(define-public (create-lease (tenant principal) (arbiter principal) (rent uint) (deposit uint))
    (let ((lease-id (var-get next-lease-id)))
        ;; Input validation
        (asserts! (not (is-eq tenant tx-sender)) ERR_SAME_PRINCIPAL)
        (asserts! (not (is-eq arbiter tx-sender)) ERR_SAME_PRINCIPAL)
        (asserts! (not (is-eq tenant arbiter)) ERR_SAME_PRINCIPAL)
        (asserts! (> rent u0) ERR_INVALID_AMOUNT)
        (asserts! (> deposit u0) ERR_INVALID_AMOUNT)

        (map-set leases lease-id {
            landlord: tx-sender,
            tenant: tenant,
            arbiter: arbiter,
            rent-amount: rent,
            deposit-amount: deposit,
            status: "pending",
            tenant-signed: false,
            landlord-termination-consent: false,
            tenant-termination-consent: false
        })
        (var-set next-lease-id (+ lease-id u1))
        (print {type: "create-lease", lease-id: lease-id, landlord: tx-sender, tenant: tenant})
        (ok lease-id)
    )
)

;; @desc Tenant signs the lease and deposits the security fund.
;; @param lease-id: The ID of the lease to sign.
(define-public (sign-and-deposit (lease-id uint))
    (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get tenant lease)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status lease) "pending") ERR_INVALID_LEASE_STATUS)
        (asserts! (not (get tenant-signed lease)) ERR_ALREADY_SIGNED)

        ;; Transfer security deposit to contract escrow
        (try! (stx-transfer? (get deposit-amount lease) tx-sender (as-contract tx-sender)))

        (map-set leases lease-id (merge lease {status: "active", tenant-signed: true}))
        (print {type: "sign-and-deposit", lease-id: lease-id, tenant: tx-sender})
        (ok true)
    )
)

;; @desc Tenant records a rent payment for a given cycle (e.g., month number).
;; @param lease-id: The ID of the lease.
;; @param cycle: The payment cycle identifier (e.g., u1 for month 1).
(define-public (record-rent-payment (lease-id uint) (cycle uint))
    (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get tenant lease)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status lease) "active") ERR_INVALID_LEASE_STATUS)
        (asserts! (> cycle u0) ERR_INVALID_AMOUNT)

        (map-set rent-payments {lease-id: lease-id, payment-cycle: cycle} true)
        (print {type: "rent-payment", lease-id: lease-id, cycle: cycle, tenant: tx-sender})
        (ok true)
    )
)

;; --- Termination and Payout Logic ---

;; @desc A party signals their consent to terminate the lease.
;; @param lease-id: The ID of the lease.
(define-public (consent-to-terminate (lease-id uint))
    (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
        (asserts! (or (is-eq tx-sender (get landlord lease)) (is-eq tx-sender (get tenant lease))) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status lease) "active") ERR_INVALID_LEASE_STATUS)

        (if (is-eq tx-sender (get landlord lease))
            (map-set leases lease-id (merge lease {landlord-termination-consent: true}))
            (map-set leases lease-id (merge lease {tenant-termination-consent: true}))
        )
        (print {type: "consent-to-terminate", lease-id: lease-id, party: tx-sender})
        (ok true)
    )
)

;; @desc Releases the security deposit after mutual consent.
;; @param lease-id: The ID of the lease.
(define-public (release-deposit-on-consent (lease-id uint))
    (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
        (asserts! (is-eq (get status lease) "active") ERR_INVALID_LEASE_STATUS)
        (asserts! (and (get landlord-termination-consent lease) (get tenant-termination-consent lease)) ERR_TERMINATION_NOT_AGREED)

        (try! (as-contract (stx-transfer? (get deposit-amount lease) tx-sender (get tenant lease))))
        (map-set leases lease-id (merge lease {status: "terminated"}))
        (print {type: "release-deposit", lease-id: lease-id, amount: (get deposit-amount lease)})
        (ok true)
    )
)

;; --- Dispute Resolution ---

;; @desc Landlord or tenant flags the lease for arbitration.
;; @param lease-id: The ID of the lease.
(define-public (initiate-dispute (lease-id uint))
    (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
        (asserts! (or (is-eq tx-sender (get landlord lease)) (is-eq tx-sender (get tenant lease))) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status lease) "active") ERR_INVALID_LEASE_STATUS)

        (map-set leases lease-id (merge lease {status: "disputed"}))
        (print {type: "dispute-initiated", lease-id: lease-id, by: tx-sender})
        (ok true)
    )
)

;; @desc Arbiter resolves the dispute and splits the deposit.
;; @param lease-id: The ID of the lease.
;; @param amount-to-landlord: The amount of the deposit to award to the landlord.
;; @param amount-to-tenant: The amount of the deposit to award to the tenant.
(define-public (resolve-dispute (lease-id uint) (amount-to-landlord uint) (amount-to-tenant uint))
    (let ((lease (unwrap! (map-get? leases lease-id) ERR_LEASE_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get arbiter lease)) ERR_ARBITER_ONLY)
        (asserts! (is-eq (get status lease) "disputed") ERR_LEASE_NOT_DISPUTED)
        (asserts! (is-eq (+ amount-to-landlord amount-to-tenant) (get deposit-amount lease)) ERR_INVALID_SPLIT)

        (if (> amount-to-landlord u0)
            (try! (as-contract (stx-transfer? amount-to-landlord tx-sender (get landlord lease))))
            true
        )
        (if (> amount-to-tenant u0)
            (try! (as-contract (stx-transfer? amount-to-tenant tx-sender (get tenant lease))))
            true
        )

        (map-set leases lease-id (merge lease {status: "terminated"}))
        (print {type: "dispute-resolved", lease-id: lease-id, to-landlord: amount-to-landlord, to-tenant: amount-to-tenant})
        (ok true)
    )
)

;; --- Read-Only Functions ---
(define-read-only (get-lease-details (lease-id uint))
    (map-get? leases lease-id)
)

(define-read-only (get-rent-payment-status (lease-id uint) (cycle uint))
    (is-some (map-get? rent-payments {lease-id: lease-id, payment-cycle: cycle}))
)

(define-read-only (get-next-lease-id)
    (var-get next-lease-id)
)