;; title: HoldStack
;; version: 1.0.0
;; summary: A payment holding protocol for high-value transactions with multi-party release conditions
;; description: This contract enables secure escrow of STX tokens with multi-party approval requirements
;; for releasing funds. Ideal for high-value transactions where multiple parties need to approve before funds are released.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-escrow-not-found (err u102))
(define-constant err-escrow-already-exists (err u103))
(define-constant err-insufficient-amount (err u104))
(define-constant err-already-released (err u105))
(define-constant err-already-cancelled (err u106))
(define-constant err-cannot-cancel (err u107))
(define-constant err-already-approved (err u108))
(define-constant err-insufficient-approvals (err u109))
(define-constant err-invalid-recipient (err u110))
(define-constant err-invalid-approver (err u111))
(define-constant err-transfer-failed (err u112))

;; data vars
(define-data-var escrow-nonce uint u0)

;; data maps
;; Main escrow data structure
(define-map escrows
    { escrow-id: uint }
    {
        sender: principal,
        recipient: principal,
        amount: uint,
        approvers: (list 10 principal),
        required-approvals: uint,
        current-approvals: uint,
        is-released: bool,
        is-cancelled: bool,
        created-at: uint,
        memo: (string-ascii 256)
    }
)

;; Track individual approvals
(define-map approvals
    { escrow-id: uint, approver: principal }
    { approved: bool, approved-at: uint }
)

;; Track user escrows for easy querying
(define-map user-escrows
    { user: principal }
    { escrow-ids: (list 100 uint) }
)

;; read only functions

;; Get escrow details
(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows { escrow-id: escrow-id })
)

;; Get approval status for a specific approver
(define-read-only (get-approval (escrow-id uint) (approver principal))
    (map-get? approvals { escrow-id: escrow-id, approver: approver })
)

;; Get user's escrow IDs
(define-read-only (get-user-escrows (user principal))
    (map-get? user-escrows { user: user })
)

;; Get current escrow nonce
(define-read-only (get-current-nonce)
    (ok (var-get escrow-nonce))
)

;; Check if an address is an approver for an escrow
(define-read-only (is-approver (escrow-id uint) (approver principal))
    (match (get-escrow escrow-id)
        escrow-data (ok (is-some (index-of (get approvers escrow-data) approver)))
        (err err-escrow-not-found)
    )
)

;; public functions

;; Create a new escrow
(define-public (create-escrow
    (recipient principal)
    (amount uint)
    (approvers (list 10 principal))
    (required-approvals uint)
    (memo (string-ascii 256))
)
    (let
        (
            (escrow-id (var-get escrow-nonce))
            (sender tx-sender)
        )
        ;; Validations
        (asserts! (> amount u0) err-insufficient-amount)
        (asserts! (not (is-eq recipient sender)) err-invalid-recipient)
        (asserts! (> (len approvers) u0) err-invalid-approver)
        (asserts! (<= required-approvals (len approvers)) err-invalid-approver)
        (asserts! (> required-approvals u0) err-invalid-approver)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount sender (as-contract tx-sender)))

        ;; Create escrow record
        (map-set escrows
            { escrow-id: escrow-id }
            {
                sender: sender,
                recipient: recipient,
                amount: amount,
                approvers: approvers,
                required-approvals: required-approvals,
                current-approvals: u0,
                is-released: false,
                is-cancelled: false,
                created-at: stacks-block-height,
                memo: memo
            }
        )

        ;; Update user escrows for sender
        (map-set user-escrows
            { user: sender }
            { escrow-ids: (unwrap-panic (as-max-len?
                (append (default-to (list) (get escrow-ids (get-user-escrows sender))) escrow-id)
                u100)) }
        )

        ;; Update user escrows for recipient
        (map-set user-escrows
            { user: recipient }
            { escrow-ids: (unwrap-panic (as-max-len?
                (append (default-to (list) (get escrow-ids (get-user-escrows recipient))) escrow-id)
                u100)) }
        )

        ;; Increment nonce
        (var-set escrow-nonce (+ escrow-id u1))

        (ok escrow-id)
    )
)

;; Approve an escrow release
(define-public (approve-release (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (get-escrow escrow-id) err-escrow-not-found))
            (approver tx-sender)
        )
        ;; Validations
        (asserts! (not (get is-released escrow-data)) err-already-released)
        (asserts! (not (get is-cancelled escrow-data)) err-already-cancelled)
        (asserts! (is-some (index-of (get approvers escrow-data) approver)) err-not-authorized)
        (asserts! (is-none (get-approval escrow-id approver)) err-already-approved)

        ;; Record approval
        (map-set approvals
            { escrow-id: escrow-id, approver: approver }
            { approved: true, approved-at: stacks-block-height }
        )

        ;; Update approval count
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow-data { current-approvals: (+ (get current-approvals escrow-data) u1) })
        )

        (ok true)
    )
)

;; Release funds to recipient (can be called by anyone once approvals are met)
(define-public (release-funds (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (get-escrow escrow-id) err-escrow-not-found))
        )
        ;; Validations
        (asserts! (not (get is-released escrow-data)) err-already-released)
        (asserts! (not (get is-cancelled escrow-data)) err-already-cancelled)
        (asserts! (>= (get current-approvals escrow-data) (get required-approvals escrow-data))
            err-insufficient-approvals)

        ;; Transfer funds to recipient
        (try! (as-contract (stx-transfer?
            (get amount escrow-data)
            tx-sender
            (get recipient escrow-data)
        )))

        ;; Mark as released
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow-data { is-released: true })
        )

        (ok true)
    )
)

;; Cancel escrow (only sender can cancel if not yet released)
(define-public (cancel-escrow (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (get-escrow escrow-id) err-escrow-not-found))
        )
        ;; Validations
        (asserts! (is-eq tx-sender (get sender escrow-data)) err-not-authorized)
        (asserts! (not (get is-released escrow-data)) err-already-released)
        (asserts! (not (get is-cancelled escrow-data)) err-already-cancelled)

        ;; Refund to sender
        (try! (as-contract (stx-transfer?
            (get amount escrow-data)
            tx-sender
            (get sender escrow-data)
        )))

        ;; Mark as cancelled
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow-data { is-cancelled: true })
        )

        (ok true)
    )
)
