(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-property-occupied (err u106))
(define-constant err-lease-not-active (err u107))
(define-constant err-voting-closed (err u108))
(define-constant err-already-voted (err u109))

(define-data-var next-property-id uint u1)
(define-data-var next-proposal-id uint u1)

(define-map properties
    { property-id: uint }
    {
        landlord: principal,
        tenant: (optional principal),
        rent-amount: uint,
        deposit-amount: uint,
        lease-start: (optional uint),
        lease-end: (optional uint),
        property-address: (string-ascii 256),
        is-active: bool,
    }
)

(define-map rental-payments
    {
        property-id: uint,
        payment-month: uint,
    }
    {
        amount: uint,
        paid-at: uint,
        paid-by: principal,
    }
)

(define-map security-deposits
    { property-id: uint }
    {
        amount: uint,
        deposited-by: principal,
        deposited-at: uint,
        is-returned: bool,
    }
)

(define-map proposals
    { proposal-id: uint }
    {
        property-id: uint,
        proposer: principal,
        proposal-type: (string-ascii 64),
        description: (string-ascii 512),
        created-at: uint,
        voting-end: uint,
        votes-for: uint,
        votes-against: uint,
        is-executed: bool,
    }
)

(define-map votes
    {
        proposal-id: uint,
        voter: principal,
    }
    { vote: bool }
)

(define-map dao-members
    { member: principal }
    {
        stake: uint,
        joined-at: uint,
    }
)

(define-public (register-property
        (rent-amount uint)
        (deposit-amount uint)
        (property-address (string-ascii 256))
    )
    (let ((property-id (var-get next-property-id)))
        (asserts! (> rent-amount u0) err-invalid-amount)
        (asserts! (> deposit-amount u0) err-invalid-amount)
        (map-set properties { property-id: property-id } {
            landlord: tx-sender,
            tenant: none,
            rent-amount: rent-amount,
            deposit-amount: deposit-amount,
            lease-start: none,
            lease-end: none,
            property-address: property-address,
            is-active: true,
        })
        (var-set next-property-id (+ property-id u1))
        (ok property-id)
    )
)

(define-public (rent-property
        (property-id uint)
        (lease-duration uint)
    )
    (let ((property (unwrap! (map-get? properties { property-id: property-id }) err-not-found)))
        (asserts! (get is-active property) err-not-found)
        (asserts! (is-none (get tenant property)) err-property-occupied)
        (asserts! (> lease-duration u0) err-invalid-amount)
        (let (
                (deposit-amount (get deposit-amount property))
                (current-block burn-block-height)
                (lease-end (+ current-block lease-duration))
            )
            (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
            (map-set properties { property-id: property-id }
                (merge property {
                    tenant: (some tx-sender),
                    lease-start: (some current-block),
                    lease-end: (some lease-end),
                })
            )
            (map-set security-deposits { property-id: property-id } {
                amount: deposit-amount,
                deposited-by: tx-sender,
                deposited-at: current-block,
                is-returned: false,
            })
            (ok true)
        )
    )
)

(define-public (pay-rent (property-id uint))
    (let ((property (unwrap! (map-get? properties { property-id: property-id }) err-not-found)))
        (asserts! (is-eq (some tx-sender) (get tenant property)) err-unauthorized)
        (let (
                (rent-amount (get rent-amount property))
                (current-block burn-block-height)
                (payment-month (/ current-block u144))
            )
            (asserts!
                (is-none (map-get? rental-payments {
                    property-id: property-id,
                    payment-month: payment-month,
                }))
                err-already-exists
            )
            (try! (stx-transfer? rent-amount tx-sender (get landlord property)))
            (map-set rental-payments {
                property-id: property-id,
                payment-month: payment-month,
            } {
                amount: rent-amount,
                paid-at: current-block,
                paid-by: tx-sender,
            })
            (ok true)
        )
    )
)

(define-public (end-lease (property-id uint))
    (let ((property (unwrap! (map-get? properties { property-id: property-id }) err-not-found)))
        (asserts!
            (or
                (is-eq tx-sender (get landlord property))
                (is-eq (some tx-sender) (get tenant property))
            )
            err-unauthorized
        )
        (let (
                (current-block burn-block-height)
                (lease-end (unwrap! (get lease-end property) err-lease-not-active))
            )
            (asserts! (>= current-block lease-end) err-lease-not-active)
            (map-set properties { property-id: property-id }
                (merge property {
                    tenant: none,
                    lease-start: none,
                    lease-end: none,
                })
            )
            (ok true)
        )
    )
)

(define-public (return-deposit (property-id uint))
    (let (
            (property (unwrap! (map-get? properties { property-id: property-id })
                err-not-found
            ))
            (deposit (unwrap! (map-get? security-deposits { property-id: property-id })
                err-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get landlord property)) err-unauthorized)
        (asserts! (is-none (get tenant property)) err-property-occupied)
        (asserts! (not (get is-returned deposit)) err-already-exists)
        (try! (as-contract (stx-transfer? (get amount deposit) tx-sender (get deposited-by deposit))))
        (map-set security-deposits { property-id: property-id }
            (merge deposit { is-returned: true })
        )
        (ok true)
    )
)

(define-public (join-dao (stake-amount uint))
    (begin
        (asserts! (> stake-amount u0) err-invalid-amount)
        (asserts! (is-none (map-get? dao-members { member: tx-sender }))
            err-already-exists
        )
        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
        (map-set dao-members { member: tx-sender } {
            stake: stake-amount,
            joined-at: burn-block-height,
        })
        (ok true)
    )
)

(define-public (create-proposal
        (property-id uint)
        (proposal-type (string-ascii 64))
        (description (string-ascii 512))
        (voting-duration uint)
    )
    (let (
            (proposal-id (var-get next-proposal-id))
            (current-block burn-block-height)
        )
        (asserts! (is-some (map-get? dao-members { member: tx-sender }))
            err-unauthorized
        )
        (asserts! (is-some (map-get? properties { property-id: property-id }))
            err-not-found
        )
        (asserts! (> voting-duration u0) err-invalid-amount)
        (map-set proposals { proposal-id: proposal-id } {
            property-id: property-id,
            proposer: tx-sender,
            proposal-type: proposal-type,
            description: description,
            created-at: current-block,
            voting-end: (+ current-block voting-duration),
            votes-for: u0,
            votes-against: u0,
            is-executed: false,
        })
        (var-set next-proposal-id (+ proposal-id u1))
        (ok proposal-id)
    )
)

(define-public (vote-on-proposal
        (proposal-id uint)
        (vote-for bool)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (member (unwrap! (map-get? dao-members { member: tx-sender })
                err-unauthorized
            ))
            (current-block burn-block-height)
        )
        (asserts! (< current-block (get voting-end proposal)) err-voting-closed)
        (asserts!
            (is-none (map-get? votes {
                proposal-id: proposal-id,
                voter: tx-sender,
            }))
            err-already-voted
        )
        (let ((stake-weight (get stake member)))
            (if vote-for
                (map-set proposals { proposal-id: proposal-id }
                    (merge proposal { votes-for: (+ (get votes-for proposal) stake-weight) })
                )
                (map-set proposals { proposal-id: proposal-id }
                    (merge proposal { votes-against: (+ (get votes-against proposal) stake-weight) })
                )
            )
            (map-set votes {
                proposal-id: proposal-id,
                voter: tx-sender,
            } { vote: vote-for }
            )
            (ok true)
        )
    )
)

(define-public (execute-proposal (proposal-id uint))
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (current-block burn-block-height)
        )
        (asserts! (>= current-block (get voting-end proposal)) err-voting-closed)
        (asserts! (not (get is-executed proposal)) err-already-exists)
        (asserts! (> (get votes-for proposal) (get votes-against proposal))
            err-unauthorized
        )
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { is-executed: true })
        )
        (ok true)
    )
)

(define-read-only (get-property (property-id uint))
    (map-get? properties { property-id: property-id })
)

(define-read-only (get-rental-payment
        (property-id uint)
        (payment-month uint)
    )
    (map-get? rental-payments {
        property-id: property-id,
        payment-month: payment-month,
    })
)

(define-read-only (get-security-deposit (property-id uint))
    (map-get? security-deposits { property-id: property-id })
)

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-dao-member (member principal))
    (map-get? dao-members { member: member })
)

(define-read-only (get-vote
        (proposal-id uint)
        (voter principal)
    )
    (map-get? votes {
        proposal-id: proposal-id,
        voter: voter,
    })
)

(define-read-only (get-next-property-id)
    (var-get next-property-id)
)

(define-read-only (get-next-proposal-id)
    (var-get next-proposal-id)
)
