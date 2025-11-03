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
(define-constant err-escrow-not-found (err u110))
(define-constant err-escrow-already-released (err u111))
(define-constant err-maintenance-not-found (err u112))
(define-constant err-maintenance-already-completed (err u113))
(define-constant err-invalid-priority (err u114))

(define-data-var next-property-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var next-maintenance-id uint u1)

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

(define-map rent-escrow
    {
        property-id: uint,
        payment-month: uint,
    }
    {
        amount: uint,
        tenant: principal,
        landlord: principal,
        escrowed-at: uint,
        release-at: uint,
        is-released: bool,
        dispute-raised: bool,
    }
)

(define-map maintenance-requests
    { maintenance-id: uint }
    {
        property-id: uint,
        tenant: principal,
        landlord: principal,
        title: (string-ascii 128),
        description: (string-ascii 512),
        priority: uint, ;; 1=low, 2=medium, 3=high, 4=urgent
        created-at: uint,
        status: uint, ;; 1=pending, 2=in-progress, 3=completed, 4=rejected
        estimated-cost: uint,
        actual-cost: (optional uint),
        completed-at: (optional uint),
        contractor: (optional principal),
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

(define-public (pay-rent-to-escrow (property-id uint))
    (let ((property (unwrap! (map-get? properties { property-id: property-id }) err-not-found)))
        (asserts! (is-eq (some tx-sender) (get tenant property)) err-unauthorized)
        (let (
                (rent-amount (get rent-amount property))
                (current-block burn-block-height)
                (payment-month (/ current-block u144))
                (release-at (+ current-block u144))
            )
            (asserts!
                (is-none (map-get? rent-escrow {
                    property-id: property-id,
                    payment-month: payment-month,
                }))
                err-already-exists
            )
            (try! (stx-transfer? rent-amount tx-sender (as-contract tx-sender)))
            (map-set rent-escrow {
                property-id: property-id,
                payment-month: payment-month,
            } {
                amount: rent-amount,
                tenant: tx-sender,
                landlord: (get landlord property),
                escrowed-at: current-block,
                release-at: release-at,
                is-released: false,
                dispute-raised: false,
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

(define-public (release-escrow
        (property-id uint)
        (payment-month uint)
    )
    (let (
            (escrow (unwrap!
                (map-get? rent-escrow {
                    property-id: property-id,
                    payment-month: payment-month,
                })
                err-escrow-not-found
            ))
            (current-block burn-block-height)
        )
        (asserts! (not (get is-released escrow)) err-escrow-already-released)
        (asserts!
            (or
                (>= current-block (get release-at escrow))
                (and
                    (is-eq tx-sender (get tenant escrow))
                    (is-eq tx-sender (get landlord escrow))
                )
            )
            err-unauthorized
        )
        (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get landlord escrow))))
        (map-set rent-escrow {
            property-id: property-id,
            payment-month: payment-month,
        }
            (merge escrow { is-released: true })
        )
        (map-set rental-payments {
            property-id: property-id,
            payment-month: payment-month,
        } {
            amount: (get amount escrow),
            paid-at: current-block,
            paid-by: (get tenant escrow),
        })
        (ok true)
    )
)

(define-public (raise-escrow-dispute
        (property-id uint)
        (payment-month uint)
    )
    (let ((escrow (unwrap!
            (map-get? rent-escrow {
                property-id: property-id,
                payment-month: payment-month,
            })
            err-escrow-not-found
        )))
        (asserts!
            (or
                (is-eq tx-sender (get tenant escrow))
                (is-eq tx-sender (get landlord escrow))
            )
            err-unauthorized
        )
        (asserts! (not (get is-released escrow)) err-escrow-already-released)
        (map-set rent-escrow {
            property-id: property-id,
            payment-month: payment-month,
        }
            (merge escrow { dispute-raised: true })
        )
        (ok true)
    )
)

(define-public (resolve-escrow-dispute
        (property-id uint)
        (payment-month uint)
        (release-to-landlord bool)
    )
    (let (
            (escrow (unwrap!
                (map-get? rent-escrow {
                    property-id: property-id,
                    payment-month: payment-month,
                })
                err-escrow-not-found
            ))
            (current-block burn-block-height)
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get dispute-raised escrow) err-unauthorized)
        (asserts! (not (get is-released escrow)) err-escrow-already-released)
        (let ((recipient (if release-to-landlord
                (get landlord escrow)
                (get tenant escrow)
            )))
            (try! (as-contract (stx-transfer? (get amount escrow) tx-sender recipient)))
            (map-set rent-escrow {
                property-id: property-id,
                payment-month: payment-month,
            }
                (merge escrow { is-released: true })
            )
            (if release-to-landlord
                (map-set rental-payments {
                    property-id: property-id,
                    payment-month: payment-month,
                } {
                    amount: (get amount escrow),
                    paid-at: current-block,
                    paid-by: (get tenant escrow),
                })
                true
            )
            (ok true)
        )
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

(define-read-only (get-escrow
        (property-id uint)
        (payment-month uint)
    )
    (map-get? rent-escrow {
        property-id: property-id,
        payment-month: payment-month,
    })
)

;; Maintenance Request Functions
(define-public (submit-maintenance-request
        (property-id uint)
        (title (string-ascii 128))
        (description (string-ascii 512))
        (priority uint)
        (estimated-cost uint)
    )
    (let (
            (property (unwrap! (map-get? properties { property-id: property-id })
                err-not-found
            ))
            (maintenance-id (var-get next-maintenance-id))
            (current-block burn-block-height)
        )
        (asserts! (is-eq (some tx-sender) (get tenant property)) err-unauthorized)
        (asserts! (and (>= priority u1) (<= priority u4)) err-invalid-priority)
        (asserts! (> estimated-cost u0) err-invalid-amount)
        (map-set maintenance-requests { maintenance-id: maintenance-id } {
            property-id: property-id,
            tenant: tx-sender,
            landlord: (get landlord property),
            title: title,
            description: description,
            priority: priority,
            created-at: current-block,
            status: u1, ;; pending
            estimated-cost: estimated-cost,
            actual-cost: none,
            completed-at: none,
            contractor: none,
        })
        (var-set next-maintenance-id (+ maintenance-id u1))
        (ok maintenance-id)
    )
)

(define-public (update-maintenance-status
        (maintenance-id uint)
        (new-status uint)
        (contractor (optional principal))
    )
    (let (
            (request (unwrap!
                (map-get? maintenance-requests { maintenance-id: maintenance-id })
                err-maintenance-not-found
            ))
            (current-block burn-block-height)
        )
        (asserts! (is-eq tx-sender (get landlord request)) err-unauthorized)
        (asserts! (and (>= new-status u1) (<= new-status u4))
            err-invalid-priority
        )
        (asserts! (not (is-eq (get status request) u3))
            err-maintenance-already-completed
        )
        (map-set maintenance-requests { maintenance-id: maintenance-id }
            (merge request {
                status: new-status,
                contractor: contractor,
            })
        )
        (ok true)
    )
)

(define-public (complete-maintenance-request
        (maintenance-id uint)
        (actual-cost uint)
    )
    (let (
            (request (unwrap!
                (map-get? maintenance-requests { maintenance-id: maintenance-id })
                err-maintenance-not-found
            ))
            (current-block burn-block-height)
        )
        (asserts!
            (or
                (is-eq tx-sender (get landlord request))
                (is-eq (some tx-sender) (get contractor request))
            )
            err-unauthorized
        )
        (asserts! (not (is-eq (get status request) u3))
            err-maintenance-already-completed
        )
        (asserts! (> actual-cost u0) err-invalid-amount)
        (map-set maintenance-requests { maintenance-id: maintenance-id }
            (merge request {
                status: u3, ;; completed
                actual-cost: (some actual-cost),
                completed-at: (some current-block),
            })
        )
        (ok true)
    )
)

(define-public (approve-maintenance-cost
        (maintenance-id uint)
        (approved-cost uint)
    )
    (let (
            (request (unwrap!
                (map-get? maintenance-requests { maintenance-id: maintenance-id })
                err-maintenance-not-found
            ))
            (property (unwrap!
                (map-get? properties { property-id: (get property-id request) })
                err-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get landlord request)) err-unauthorized)
        (asserts! (is-eq (get status request) u3) err-maintenance-not-found)
        ;; must be completed
        (asserts! (> approved-cost u0) err-invalid-amount)
        ;; In a real implementation, this would trigger payment to contractor
        ;; For now, we just update the record
        (map-set maintenance-requests { maintenance-id: maintenance-id }
            (merge request { actual-cost: (some approved-cost) })
        )
        (ok true)
    )
)

;; Maintenance Request Read-Only Functions
(define-read-only (get-maintenance-request (maintenance-id uint))
    (map-get? maintenance-requests { maintenance-id: maintenance-id })
)

(define-read-only (get-next-maintenance-id)
    (var-get next-maintenance-id)
)

(define-read-only (get-maintenance-status-name (status uint))
    (if (is-eq status u1)
        "pending"
        (if (is-eq status u2)
            "in-progress"
            (if (is-eq status u3)
                "completed"
                (if (is-eq status u4)
                    "rejected"
                    "unknown"
                )
            )
        )
    )
)

(define-read-only (get-priority-name (priority uint))
    (if (is-eq priority u1)
        "low"
        (if (is-eq priority u2)
            "medium"
            (if (is-eq priority u3)
                "high"
                (if (is-eq priority u4)
                    "urgent"
                    "unknown"
                )
            )
        )
    )
)

(define-public (leave-dao)
    (let (
            (member-record (unwrap! (map-get? dao-members { member: tx-sender }) (err u7001)))
            (stake-amount (get stake member-record))
            (caller tx-sender)
        )
        (asserts! (> stake-amount u0) (err u7002))
        (try! (as-contract (stx-transfer? stake-amount tx-sender caller)))
        (map-set dao-members { member: caller }
            (merge member-record { stake: u0 })
        )
        (ok true)
    )
)
