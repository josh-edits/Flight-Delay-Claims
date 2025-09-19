# Travel Delay Compensation Smart Contract

## Overview

This smart contract provides an automated system for handling flight delay compensation claims on the Stacks blockchain. It enables passengers to submit claims for flight delays, allows authorized operators to approve or reject claims, and automates the compensation payment process.

## Features

- **Flight Registration**: Airlines can register flights with departure/arrival times and route information
- **Automated Compensation Calculation**: Base compensation multiplied by delay hours
- **Claim Management**: Submit, approve, reject, and process compensation claims
- **Role-Based Access Control**: Contract owner and airline operators have different permissions
- **Batch Processing**: Process multiple payments in a single transaction
- **Emergency Controls**: Pause contract functionality and emergency fund withdrawal

## Contract Constants

- **Minimum Delay**: 2 hours required for compensation eligibility
- **Maximum Delay**: 24 hours maximum claimable delay
- **Base Compensation**: 100 STX per delay hour
- **Claim Expiry**: Claims expire after ~100 days (144,000 blocks)

## Data Structures

### Flights Map
Stores flight information including airline, departure/arrival times, route, and active status.

### Claims Map
Contains claim details including passenger, flight ID, delay hours, compensation amount, status, and evidence hash.

### Passenger Claims Map
Links passengers to their specific flight claims to prevent duplicate submissions.

### Airline Operators Map
Manages authorized operators for each airline.

## Core Functions

### Flight Management

#### `register-flight`
```clarity
(register-flight flight-id airline departure-time arrival-time route)
```
Registers a new flight in the system. Can be called by contract owner or authorized airline operators.

**Parameters:**
- `flight-id`: Unique flight identifier (max 20 characters)
- `airline`: Airline name (max 50 characters)
- `departure-time`: Scheduled departure timestamp
- `arrival-time`: Scheduled arrival timestamp
- `route`: Flight route description (max 100 characters)

### Claim Processing

#### `submit-claim`
```clarity
(submit-claim flight-id delay-hours evidence-hash)
```
Allows passengers to submit delay compensation claims.

**Parameters:**
- `flight-id`: The affected flight identifier
- `delay-hours`: Number of hours delayed (2-24 hours)
- `evidence-hash`: Hash of supporting evidence (max 64 characters)

**Returns:** Unique claim ID

#### `approve-claim`
```clarity
(approve-claim claim-id)
```
Approves a pending claim. Can be called by contract owner or authorized airline operator.

#### `reject-claim`
```clarity
(reject-claim claim-id)
```
Rejects a pending claim. Can be called by contract owner or authorized airline operator.

#### `process-payment`
```clarity
(process-payment claim-id)
```
Processes payment for an approved claim. Only callable by contract owner.

### Administrative Functions

#### `register-airline-operator`
```clarity
(register-airline-operator airline operator)
```
Registers an authorized operator for an airline. Only callable by contract owner.

#### `fund-contract`
```clarity
(fund-contract amount)
```
Adds funds to the contract balance for compensation payments.

#### `toggle-pause`
```clarity
(toggle-pause)
```
Pauses or unpauses contract functionality. Only callable by contract owner.

## Read-Only Functions

### Information Retrieval

- `get-flight-info(flight-id)`: Returns flight details
- `get-claim-info(claim-id)`: Returns claim information
- `get-passenger-claim(passenger, flight-id)`: Gets passenger's claim for specific flight
- `calculate-compensation(delay-hours)`: Calculates compensation amount
- `get-contract-balance()`: Returns current contract balance
- `get-total-claims-paid()`: Returns total compensation paid out
- `is-claim-expired(claim-time)`: Checks if claim has expired
- `get-contract-info()`: Returns contract overview information

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-NOT-AUTHORIZED | Caller not authorized for this action |
| 101 | ERR-INVALID-FLIGHT | Flight information is invalid |
| 102 | ERR-CLAIM-EXISTS | Claim already exists for this passenger/flight |
| 103 | ERR-CLAIM-NOT-FOUND | Claim ID not found |
| 104 | ERR-INSUFFICIENT-FUNDS | Contract balance insufficient for payment |
| 105 | ERR-INVALID-DELAY | Delay hours outside valid range (2-24) |
| 106 | ERR-CLAIM-EXPIRED | Claim has expired |
| 107 | ERR-INVALID-AMOUNT | Amount parameter is invalid |
| 108 | ERR-ALREADY-PROCESSED | Claim already processed |
| 109 | ERR-INVALID-STATUS | Invalid claim status |
| 110 | ERR-INVALID-INPUT | Invalid input parameter |
| 111 | ERR-INVALID-FLIGHT-ID | Flight ID format invalid |
| 112 | ERR-INVALID-AIRLINE | Airline name format invalid |
| 113 | ERR-INVALID-ROUTE | Route description format invalid |
| 114 | ERR-INVALID-EVIDENCE | Evidence hash format invalid |