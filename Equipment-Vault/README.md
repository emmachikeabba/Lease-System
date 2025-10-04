# Decentralized Equipment Lease Marketplace

A peer-to-peer equipment leasing platform built on the Stacks blockchain, enabling transparent and automated equipment rental agreements with tokenized lease rights.

## Overview

This smart contract facilitates direct equipment leasing between owners (lessors) and renters (lessees) without intermediaries. Lease rights are represented as NFTs, allowing for secondary market transfers. The platform includes automated payment processing, maintenance tracking, and comprehensive equipment registry management.

## Key Features

- **Equipment Registry**: Register and manage equipment listings with detailed specifications
- **Automated Lease Management**: Create and manage lease agreements with predefined terms
- **Tokenized Lease Rights**: NFT-based lease tokens enabling transfer of rental agreements
- **Payment Processing**: Automated monthly payments with platform fee collection
- **Maintenance Tracking**: Log and monitor equipment service history
- **Security Deposits**: Built-in deposit management for lease protection
- **Multi-Category Support**: Construction, medical, industrial, technology, and automotive equipment

## Contract Architecture

### Data Structures

**Equipment Registry**
- Equipment identification and metadata
- Owner information and value estimates
- Availability status and condition ratings
- Maintenance scheduling

**Lease Registry**
- Complete lease terms and parties
- Duration and payment schedules
- Active status and payment tracking
- Security deposit management

**Payment History**
- Transaction records for all payments
- Payment type classification
- Timestamp and payer information

**Maintenance Log**
- Service records per equipment
- Cost tracking and service notes
- Maintenance provider information

### Equipment Categories

- Construction
- Medical
- Industrial
- Technology
- Automotive

### Condition Ratings

- New
- Excellent
- Good
- Fair

### Payment Types

- Monthly: Regular rental payments
- Deposit: Security deposit transactions
- Penalty: Late payment or damage fees
- Maintenance: Service-related payments

## Core Functions

### Equipment Management

**register-equipment**
```clarity
(register-equipment 
  (name (string-ascii 256))
  (description (string-ascii 512))
  (value uint)
  (category (string-ascii 64))
  (condition (string-ascii 32)))
```
Register new equipment for leasing. Returns equipment ID.

**set-equipment-availability**
```clarity
(set-equipment-availability 
  (equipment-id uint)
  (available bool))
```
Update equipment availability status. Owner only.

### Lease Operations

**create-lease**
```clarity
(create-lease
  (equipment-id uint)
  (lessee principal)
  (duration uint)
  (monthly-rate uint)
  (deposit uint))
```
Create new lease agreement. Mints NFT lease token to lessee. Returns lease ID.

**make-payment**
```clarity
(make-payment
  (lease-id uint)
  (payment-type (string-ascii 32)))
```
Process lease payment with automatic platform fee deduction. Returns payment ID.

**end-lease**
```clarity
(end-lease (lease-id uint))
```
Terminate active lease, release equipment, and burn lease token.

**transfer-lease**
```clarity
(transfer-lease
  (lease-id uint)
  (new-lessee principal))
```
Transfer lease rights to new lessee via NFT transfer.

### Maintenance

**log-maintenance**
```clarity
(log-maintenance
  (equipment-id uint)
  (service-type (string-ascii 64))
  (cost uint)
  (notes (string-ascii 256)))
```
Record maintenance service. Updates next maintenance due date. Returns maintenance ID.

### Read-Only Functions

- **get-equipment**: Retrieve equipment details
- **get-lease**: Retrieve lease agreement details
- **get-payment**: Retrieve payment transaction details
- **get-maintenance**: Retrieve maintenance record
- **is-payment-overdue**: Check if lease payment is overdue
- **is-maintenance-due**: Check if equipment maintenance is due
- **get-lease-token-owner**: Get current holder of lease NFT
- **get-equipment-count**: Total registered equipment
- **get-lease-count**: Total lease agreements

## Administrative Functions

**set-contract-owner**
Transfer contract ownership to new administrator.

**set-platform-fee**
Update platform fee rate (maximum 10%, expressed in basis points).

**toggle-pause**
Emergency pause/unpause marketplace operations.

**emergency-withdraw**
Withdraw contract funds during paused state only.

## Technical Specifications

### Blockchain Constants

- Blocks per month: 4,320 blocks
- Blocks per quarter: 8,640 blocks
- Maximum platform fee: 10% (1000 basis points)
- Basis points divisor: 10,000

### Fee Structure

Platform fees are calculated as:
```
platform-fee = (payment-amount * platform-fee-rate) / 10000
lessor-amount = payment-amount - platform-fee
```

Default platform fee: 2.5% (250 basis points)

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (100): Caller lacks required permissions
- ERR-NOT-FOUND (101): Requested entity does not exist
- ERR-ALREADY-EXISTS (102): Entity already registered
- ERR-INVALID-AMOUNT (103): Invalid monetary amount
- ERR-INSUFFICIENT-FUNDS (104): Insufficient balance for operation
- ERR-LEASE-EXPIRED (105): Lease period has ended
- ERR-LEASE-INACTIVE (106): Lease is not currently active
- ERR-INVALID-DURATION (107): Invalid lease duration specified
- ERR-EQUIPMENT-UNAVAILABLE (108): Equipment not available for lease
- ERR-PAYMENT-FAILED (109): Payment transaction failed
- ERR-INVALID-PRINCIPAL (110): Invalid principal address
- ERR-MAINTENANCE-REQUIRED (111): Maintenance must be performed
- ERR-INVALID-INPUT (112): Invalid input parameters

## Usage Examples

### Registering Equipment

```clarity
(contract-call? .equipment-lease register-equipment
  "Caterpillar 320 Excavator"
  "Heavy-duty excavator, 20-ton class, diesel engine"
  u50000000000
  "construction"
  "excellent")
```

### Creating a Lease

```clarity
(contract-call? .equipment-lease create-lease
  u1                    ;; equipment-id
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u129600               ;; 30-day duration
  u1000000              ;; monthly rate (1 STX)
  u2000000)             ;; security deposit (2 STX)
```

### Making Monthly Payment

```clarity
(contract-call? .equipment-lease make-payment
  u1                    ;; lease-id
  "monthly")
```

### Logging Maintenance

```clarity
(contract-call? .equipment-lease log-maintenance
  u1                    ;; equipment-id
  "Engine oil change"
  u500000               ;; cost
  "Regular maintenance, replaced filters")
```

## Security Considerations

- All state-changing functions require marketplace to be active (not paused)
- Equipment ownership verified before modifications
- Lease party authorization required for lease operations
- Payment amounts and durations validated
- NFT-based lease rights prevent unauthorized transfers
- Emergency pause mechanism for critical situations
- Standard principal validation for all addresses

## Deployment Notes

- Contract owner set to deploying principal
- Default platform fee: 2.5%
- Initial state: active (not paused)
- All counters initialized to zero