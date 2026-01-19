;; title: PillTrack
;; version: 1.0.0
;; summary: Pharmaceutical batch tracking using NFTs for anti-counterfeiting
;; description: Tracks pharmaceutical products using a non-fungible token (NFT) per batch,
;;              providing irrefutable, on-chain anti-counterfeiting proof.

;; traits
;;

;; token definitions
(define-non-fungible-token pill-batch uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-batch-not-found (err u102))
(define-constant err-batch-already-exists (err u103))
(define-constant err-invalid-batch-id (err u104))
(define-constant err-batch-recalled (err u105))
(define-constant err-invalid-status (err u106))

;; Batch status codes
(define-constant status-manufactured u1)
(define-constant status-in-transit u2)
(define-constant status-at-distributor u3)
(define-constant status-at-pharmacy u4)
(define-constant status-dispensed u5)
(define-constant status-recalled u6)

;; data vars
(define-data-var batch-id-nonce uint u0)

;; data maps
;; Stores batch metadata
(define-map batch-info
    uint
    {
        product-name: (string-ascii 64),
        manufacturer: principal,
        manufacture-date: uint,
        expiry-date: uint,
        lot-number: (string-ascii 32),
        quantity: uint,
        status: uint,
        recalled: bool
    }
)

;; Stores custody chain for each batch
(define-map batch-custody
    { batch-id: uint, index: uint }
    {
        custodian: principal,
        timestamp: uint,
        location: (string-ascii 64),
        action: (string-ascii 32)
    }
)

;; Tracks custody chain length for each batch
(define-map batch-custody-count uint uint)

;; Authorized manufacturers who can create batches
(define-map authorized-manufacturers principal bool)

;; Authorized handlers who can transfer custody
(define-map authorized-handlers principal bool)

;; public functions

;; Add an authorized manufacturer (owner only)
(define-public (add-manufacturer (manufacturer principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-manufacturers manufacturer true))
    )
)

;; Remove an authorized manufacturer (owner only)
(define-public (remove-manufacturer (manufacturer principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-manufacturers manufacturer false))
    )
)

;; Add an authorized handler (owner only)
(define-public (add-handler (handler principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-handlers handler true))
    )
)

;; Remove an authorized handler (owner only)
(define-public (remove-handler (handler principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-handlers handler false))
    )
)

;; Mint a new batch NFT (manufacturers only)
(define-public (create-batch
    (product-name (string-ascii 64))
    (expiry-date uint)
    (lot-number (string-ascii 32))
    (quantity uint)
    (location (string-ascii 64)))
    (let
        (
            (new-batch-id (+ (var-get batch-id-nonce) u1))
            (caller tx-sender)
        )
        ;; Check if caller is an authorized manufacturer or contract owner
        (asserts! (or
            (is-eq caller contract-owner)
            (default-to false (map-get? authorized-manufacturers caller))
        ) err-not-authorized)

        ;; Mint the NFT
        (try! (nft-mint? pill-batch new-batch-id caller))

        ;; Store batch metadata
        (map-set batch-info new-batch-id {
            product-name: product-name,
            manufacturer: caller,
            manufacture-date: stacks-block-height,
            expiry-date: expiry-date,
            lot-number: lot-number,
            quantity: quantity,
            status: status-manufactured,
            recalled: false
        })

        ;; Initialize custody chain
        (map-set batch-custody
            { batch-id: new-batch-id, index: u0 }
            {
                custodian: caller,
                timestamp: stacks-block-height,
                location: location,
                action: "manufactured"
            }
        )
        (map-set batch-custody-count new-batch-id u1)

        ;; Update nonce
        (var-set batch-id-nonce new-batch-id)

        (ok new-batch-id)
    )
)

;; Transfer custody of a batch (authorized handlers or current owner)
(define-public (transfer-custody
    (batch-id uint)
    (new-custodian principal)
    (location (string-ascii 64))
    (action (string-ascii 32))
    (new-status uint))
    (let
        (
            (caller tx-sender)
            (current-owner (unwrap! (nft-get-owner? pill-batch batch-id) err-batch-not-found))
            (batch (unwrap! (map-get? batch-info batch-id) err-batch-not-found))
            (custody-count (default-to u0 (map-get? batch-custody-count batch-id)))
        )
        ;; Check if batch is recalled
        (asserts! (not (get recalled batch)) err-batch-recalled)

        ;; Check if caller is authorized (current owner, authorized handler, or contract owner)
        (asserts! (or
            (is-eq caller current-owner)
            (is-eq caller contract-owner)
            (default-to false (map-get? authorized-handlers caller))
        ) err-not-authorized)

        ;; Validate new status
        (asserts! (and (>= new-status status-manufactured) (<= new-status status-dispensed)) err-invalid-status)

        ;; Transfer the NFT
        (try! (nft-transfer? pill-batch batch-id current-owner new-custodian))

        ;; Update batch status
        (map-set batch-info batch-id (merge batch { status: new-status }))

        ;; Add custody record
        (map-set batch-custody
            { batch-id: batch-id, index: custody-count }
            {
                custodian: new-custodian,
                timestamp: stacks-block-height,
                location: location,
                action: action
            }
        )
        (map-set batch-custody-count batch-id (+ custody-count u1))

        (ok true)
    )
)

;; Recall a batch (manufacturer or contract owner only)
(define-public (recall-batch (batch-id uint) (reason (string-ascii 64)))
    (let
        (
            (caller tx-sender)
            (batch (unwrap! (map-get? batch-info batch-id) err-batch-not-found))
            (custody-count (default-to u0 (map-get? batch-custody-count batch-id)))
        )
        ;; Check if caller is the manufacturer or contract owner
        (asserts! (or
            (is-eq caller (get manufacturer batch))
            (is-eq caller contract-owner)
        ) err-not-authorized)

        ;; Mark batch as recalled
        (map-set batch-info batch-id (merge batch {
            status: status-recalled,
            recalled: true
        }))

        ;; Add recall record to custody chain
        (map-set batch-custody
            { batch-id: batch-id, index: custody-count }
            {
                custodian: caller,
                timestamp: stacks-block-height,
                location: reason,
                action: "recalled"
            }
        )
        (map-set batch-custody-count batch-id (+ custody-count u1))

        (ok true)
    )
)

;; read only functions

;; Verify authenticity of a batch
(define-read-only (verify-batch (batch-id uint))
    (match (map-get? batch-info batch-id)
        batch (ok {
            authentic: true,
            product-name: (get product-name batch),
            manufacturer: (get manufacturer batch),
            lot-number: (get lot-number batch),
            manufacture-date: (get manufacture-date batch),
            expiry-date: (get expiry-date batch),
            status: (get status batch),
            recalled: (get recalled batch),
            current-owner: (nft-get-owner? pill-batch batch-id)
        })
        err-batch-not-found
    )
)

;; Get batch information
(define-read-only (get-batch-info (batch-id uint))
    (map-get? batch-info batch-id)
)

;; Get current owner of a batch
(define-read-only (get-batch-owner (batch-id uint))
    (nft-get-owner? pill-batch batch-id)
)

;; Get custody record at specific index
(define-read-only (get-custody-record (batch-id uint) (index uint))
    (map-get? batch-custody { batch-id: batch-id, index: index })
)

;; Get total custody chain length for a batch
(define-read-only (get-custody-count (batch-id uint))
    (default-to u0 (map-get? batch-custody-count batch-id))
)

;; Check if a principal is an authorized manufacturer
(define-read-only (is-authorized-manufacturer (manufacturer principal))
    (default-to false (map-get? authorized-manufacturers manufacturer))
)

;; Check if a principal is an authorized handler
(define-read-only (is-authorized-handler (handler principal))
    (default-to false (map-get? authorized-handlers handler))
)

;; Get the current batch ID nonce (total batches created)
(define-read-only (get-total-batches)
    (var-get batch-id-nonce)
)

;; Get status description
(define-read-only (get-status-description (status uint))
    (if (is-eq status status-manufactured)
        (some "manufactured")
        (if (is-eq status status-in-transit)
            (some "in-transit")
            (if (is-eq status status-at-distributor)
                (some "at-distributor")
                (if (is-eq status status-at-pharmacy)
                    (some "at-pharmacy")
                    (if (is-eq status status-dispensed)
                        (some "dispensed")
                        (if (is-eq status status-recalled)
                            (some "recalled")
                            none
                        )
                    )
                )
            )
        )
    )
)

;; Check if batch is valid (exists and not recalled)
(define-read-only (is-batch-valid (batch-id uint))
    (match (map-get? batch-info batch-id)
        batch (ok (not (get recalled batch)))
        err-batch-not-found
    )
)

;; private functions
;;
