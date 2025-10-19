# Dynamic Fee Adjustment Mechanism Smart Contract

## Overview

This smart contract implements an automated dynamic fee system that adjusts based on network activity and transaction volume. The contract provides volume-based discounts, automatic fee optimization, and comprehensive tracking of transactions and fee adjustments.

## Features

- Dynamic fee calculation based on network activity
- Volume-based discount tiers
- Automated fee adjustment mechanism
- User-specific volume tracking
- Transaction history recording
- Fee adjustment history logging
- Administrative controls for fee parameters

## Fee Structure

### Base Parameters

- **Base Fee**: 1% (100 basis points)
- **Minimum Fee**: 0.1% (10 basis points)
- **Maximum Fee**: 5% (500 basis points)
- **Adjustment Multiplier**: 0.5% (50 basis points)
- **Adjustment Period**: 144 blocks (approximately 1 day)

### Volume Discount Tiers

| Tier | Volume Threshold | Discount |
|------|------------------|----------|
| 1    | 1,000,000        | 5%       |
| 2    | 5,000,000        | 10%      |
| 3    | 10,000,000       | 15%      |

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller is not authorized
- `ERR-INVALID-FEE (u101)`: Invalid fee value provided
- `ERR-INVALID-MULTIPLIER (u102)`: Invalid adjustment multiplier
- `ERR-INVALID-BOUNDS (u103)`: Invalid fee bounds
- `ERR-INSUFFICIENT-BALANCE (u104)`: Insufficient balance
- `ERR-INVALID-PERIOD (u105)`: Invalid adjustment period
- `ERR-CALCULATION-OVERFLOW (u106)`: Calculation overflow error
- `ERR-ZERO-VOLUME (u107)`: Zero volume not allowed
- `ERR-INVALID-PERCENTAGE (u108)`: Invalid percentage value

## Read-Only Functions

### get-base-fee
Returns the current base fee in basis points.

**Returns**: `(response uint)`

### get-fee-bounds
Returns the minimum and maximum fee limits.

**Returns**: `(response { min: uint, max: uint })`

### get-adjustment-params
Returns current adjustment parameters including multiplier, period, and last adjustment block.

**Returns**: `(response { multiplier: uint, period: uint, last-adjustment: uint })`

### get-network-stats
Returns total network volume and transaction count.

**Returns**: `(response { total-volume: uint, transaction-count: uint })`

### get-user-volume
Returns volume statistics for a specific user.

**Parameters**:
- `user`: principal - User address

**Returns**: `(response { total-volume: uint, last-transaction-block: uint })`

### get-fee-tier
Returns information about a specific fee tier.

**Parameters**:
- `tier-id`: uint - Tier identifier

**Returns**: `(response (optional { volume-threshold: uint, discount-percentage: uint }))`

### calculate-fee
Calculates the fee for a given amount and user, including applicable discounts.

**Parameters**:
- `amount`: uint - Transaction amount
- `user`: principal - User address

**Returns**: `(response uint)`

### get-volume-discount
Returns the applicable discount percentage based on volume.

**Parameters**:
- `volume`: uint - Total volume

**Returns**: `uint` - Discount percentage in basis points

### should-adjust-fee
Checks if enough time has passed to trigger a fee adjustment.

**Returns**: `(response bool)`

### get-transaction-history
Retrieves a specific transaction record.

**Parameters**:
- `tx-id`: uint - Transaction identifier

**Returns**: `(response (optional transaction-record))`

### get-adjustment-history
Retrieves a specific fee adjustment record.

**Parameters**:
- `adjustment-id`: uint - Adjustment identifier

**Returns**: `(response (optional adjustment-record))`

## Public Functions

### process-transaction
Processes a transaction with dynamic fee calculation.

**Parameters**:
- `amount`: uint - Transaction amount

**Returns**: `(response { amount: uint, fee: uint, total: uint })`

**Errors**:
- `ERR-ZERO-VOLUME`: Amount must be greater than zero
- `ERR-CALCULATION-OVERFLOW`: Fee calculation failed

### adjust-fee
Triggers an automatic fee adjustment based on current network metrics. Can only be called after the adjustment period has elapsed.

**Returns**: `(response { old-fee: uint, new-fee: uint, adjustment-block: uint })`

**Errors**:
- `ERR-INVALID-PERIOD`: Adjustment period has not elapsed

## Administrative Functions

### set-base-fee
Manually sets the base fee (admin only).

**Parameters**:
- `new-fee`: uint - New base fee in basis points

**Returns**: `(response uint)`

**Errors**:
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not contract owner
- `ERR-INVALID-FEE`: Fee outside allowed bounds

### set-fee-bounds
Updates the minimum and maximum fee limits (admin only).

**Parameters**:
- `new-min`: uint - New minimum fee
- `new-max`: uint - New maximum fee

**Returns**: `(response { min: uint, max: uint })`

**Errors**:
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not contract owner
- `ERR-INVALID-BOUNDS`: Invalid bounds (min >= max or min <= 0)

### set-adjustment-multiplier
Updates the fee adjustment rate (admin only).

**Parameters**:
- `new-multiplier`: uint - New multiplier in basis points (1-1000)

**Returns**: `(response uint)`

**Errors**:
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not contract owner
- `ERR-INVALID-MULTIPLIER`: Multiplier outside valid range

### set-adjustment-period
Updates the time period between automatic adjustments (admin only).

**Parameters**:
- `new-period`: uint - New period in blocks

**Returns**: `(response uint)`

**Errors**:
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not contract owner
- `ERR-INVALID-PERIOD`: Period must be greater than zero

### update-fee-tier
Creates or updates a volume discount tier (admin only).

**Parameters**:
- `tier-id`: uint - Tier identifier (1-100)
- `threshold`: uint - Volume threshold
- `discount`: uint - Discount percentage in basis points

**Returns**: `(response { tier: uint, threshold: uint, discount: uint })`

**Errors**:
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not contract owner
- `ERR-INVALID-FEE`: Invalid tier ID
- `ERR-ZERO-VOLUME`: Threshold must be greater than zero
- `ERR-INVALID-PERCENTAGE`: Discount exceeds 100%

### reset-statistics
Resets network volume and transaction count (admin only, use with caution).

**Returns**: `(response bool)`

**Errors**:
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not contract owner

## Fee Calculation Logic

1. Base fee is applied to the transaction amount
2. User's total volume is checked against discount tiers
3. Applicable discount is subtracted from the calculated fee
4. Final fee is bounded by minimum and maximum limits

## Automatic Adjustment Mechanism

The contract automatically adjusts fees based on:
- Average transaction size over the adjustment period
- Total network volume
- Transaction count

When average transaction size exceeds 100,000 units, fees increase. When below this threshold, fees decrease (bounded by min/max limits).

## Usage Example

```clarity
;; Process a transaction
(contract-call? .dynamic-fee process-transaction u1000000)

;; Calculate fee for an amount
(contract-call? .dynamic-fee calculate-fee u1000000 tx-sender)

;; Check if adjustment is needed
(contract-call? .dynamic-fee should-adjust-fee)

;; Trigger fee adjustment (if period elapsed)
(contract-call? .dynamic-fee adjust-fee)

;; Admin: Update base fee
(contract-call? .dynamic-fee set-base-fee u150)
```