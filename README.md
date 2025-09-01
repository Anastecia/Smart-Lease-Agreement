# Smart Lease Contract

A Clarity smart contract for managing rental lease agreements with security deposit escrow and dispute resolution on the Stacks blockchain.

## Overview

The Smart Lease Contract provides a decentralized solution for rental agreements, offering:
- Automated security deposit escrow
- Transparent lease management
- Built-in dispute resolution mechanism
- Immutable rent payment tracking
- Mutual consent termination process

## Features

### 🏠 **Lease Management**
- Create new lease agreements with landlord, tenant, and neutral arbiter
- Secure tenant signature and deposit process
- Track lease status throughout lifecycle

### 💰 **Financial Operations**
- Automated security deposit escrow in smart contract
- Rent payment recording and verification
- Fair deposit distribution upon termination or dispute resolution

### ⚖️ **Dispute Resolution**
- Third-party arbitration system
- Flexible deposit splitting based on arbiter decision
- Transparent dispute initiation and resolution

### 🔒 **Security Features**
- Role-based access control
- Input validation for all parameters
- Prevention of self-dealing scenarios
- Comprehensive error handling

## Contract Structure

### Data Storage

#### Leases Map
```clarity
{
  landlord: principal,
  tenant: principal,
  arbiter: principal,
  rent-amount: uint,
  deposit-amount: uint,
  status: string-ascii,
  tenant-signed: bool,
  landlord-termination-consent: bool,
  tenant-termination-consent: bool
}
```

#### Rent Payments Map
Tracks payment records using `{lease-id: uint, payment-cycle: uint}` as the key.

### Lease Status States
- **"pending"**: Lease created, awaiting tenant signature and deposit
- **"active"**: Lease signed and deposit escrowed
- **"disputed"**: Dispute initiated, awaiting arbitration
- **"terminated"**: Lease ended, deposit distributed

## Public Functions

### Lease Creation and Management

#### `create-lease`
```clarity
(create-lease (tenant principal) (arbiter principal) (rent uint) (deposit uint))
```
Creates a new lease agreement. Only callable by the landlord.

**Parameters:**
- `tenant`: The tenant's principal address
- `arbiter`: Neutral third-party for dispute resolution
- `rent`: Monthly rent amount in microSTX
- `deposit`: Security deposit amount in microSTX

**Validations:**
- All principals must be different (prevents self-dealing)
- Rent and deposit amounts must be greater than zero

#### `sign-and-deposit`
```clarity
(sign-and-deposit (lease-id uint))
```
Tenant signs the lease and deposits security funds to contract escrow.

**Requirements:**
- Only callable by the designated tenant
- Lease must be in "pending" status
- Tenant must not have already signed
- Must transfer exact deposit amount to contract

### Rent Payment Tracking

#### `record-rent-payment`
```clarity
(record-rent-payment (lease-id uint) (cycle uint))
```
Records a rent payment for a specific payment cycle.

**Parameters:**
- `lease-id`: The lease identifier
- `cycle`: Payment cycle number (e.g., u1 for month 1)

**Requirements:**
- Only callable by tenant
- Lease must be active
- Cycle must be greater than zero

### Lease Termination

#### `consent-to-terminate`
```clarity
(consent-to-terminate (lease-id uint))
```
Allows landlord or tenant to signal consent for lease termination.

**Requirements:**
- Only callable by landlord or tenant
- Lease must be active
- Both parties must consent before deposit release

#### `release-deposit-on-consent`
```clarity
(release-deposit-on-consent (lease-id uint))
```
Releases the full security deposit to tenant after mutual termination consent.

**Requirements:**
- Both landlord and tenant must have consented to termination
- Lease must be active
- Automatically transfers deposit to tenant and marks lease as terminated

### Dispute Resolution

#### `initiate-dispute`
```clarity
(initiate-dispute (lease-id uint))
```
Flags a lease for arbitration when disputes arise.

**Requirements:**
- Only callable by landlord or tenant
- Lease must be active
- Changes status to "disputed"

#### `resolve-dispute`
```clarity
(resolve-dispute (lease-id uint) (amount-to-landlord uint) (amount-to-tenant uint))
```
Arbiter resolves disputes and splits the security deposit.

**Parameters:**
- `amount-to-landlord`: Portion of deposit awarded to landlord
- `amount-to-tenant`: Portion of deposit awarded to tenant

**Requirements:**
- Only callable by designated arbiter
- Lease must be in "disputed" status
- Total split must equal original deposit amount
- Automatically distributes funds and terminates lease

## Read-Only Functions

#### `get-lease-details`
```clarity
(get-lease-details (lease-id uint))
```
Returns complete lease information for a given lease ID.

#### `get-rent-payment-status`
```clarity
(get-rent-payment-status (lease-id uint) (cycle uint))
```
Checks if rent payment has been recorded for a specific cycle.

#### `get-next-lease-id`
```clarity
(get-next-lease-id)
```
Returns the next available lease ID.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u301 | ERR_NOT_AUTHORIZED | Caller not authorized for this action |
| u302 | ERR_LEASE_NOT_FOUND | Lease ID does not exist |
| u303 | ERR_INVALID_LEASE_STATUS | Operation not valid for current lease status |
| u304 | ERR_ALREADY_SIGNED | Tenant has already signed this lease |
| u305 | ERR_FUNDS_NOT_DEPOSITED | Required funds not deposited |
| u306 | ERR_INCORRECT_DEPOSIT_AMOUNT | Deposit amount mismatch |
| u307 | ERR_TERMINATION_NOT_AGREED | Both parties must consent to termination |
| u308 | ERR_LEASE_NOT_TERMINATED | Lease must be terminated for this action |
| u309 | ERR_LEASE_IS_DISPUTED | Lease is currently under dispute |
| u310 | ERR_LEASE_NOT_DISPUTED | Lease must be disputed for this action |
| u311 | ERR_ARBITER_ONLY | Only arbiter can perform this action |
| u312 | ERR_INVALID_SPLIT | Deposit split amounts don't equal total |
| u313 | ERR_INVALID_AMOUNT | Amount must be greater than zero |
| u314 | ERR_INVALID_PRINCIPAL | Invalid principal address |
| u315 | ERR_SAME_PRINCIPAL | Principals must be different |

## Usage Flow

### Standard Lease Lifecycle

1. **Lease Creation**: Landlord calls `create-lease` with tenant, arbiter, rent, and deposit amounts
2. **Tenant Agreement**: Tenant calls `sign-and-deposit` to activate lease and escrow deposit
3. **Rent Payments**: Tenant records payments using `record-rent-payment` for each cycle
4. **Normal Termination**: 
   - Both parties call `consent-to-terminate`
   - Anyone calls `release-deposit-on-consent` to return deposit to tenant

### Dispute Resolution Flow

1. **Dispute Initiation**: Either party calls `initiate-dispute`
2. **Arbitration**: Arbiter investigates and determines fair deposit split
3. **Resolution**: Arbiter calls `resolve-dispute` with determined amounts
4. **Automatic Distribution**: Contract distributes funds and terminates lease

## Development Setup

### Prerequisites
- Clarinet 0.31.1 or compatible version
- Node.js (for testing frameworks)
- Stacks CLI (optional, for deployment)

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd smart-lease-contract

# Install Clarinet (if not already installed)
npm install -g @hirosystems/clarinet-cli

# Verify installation
clarinet --version
```

### Testing
```bash
# Run contract checks
clarinet check

# Run unit tests
clarinet test

# Check contract analysis
clarinet analyze
```

### Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Security Considerations

### Input Validation
- All user inputs are validated before processing
- Principals are checked to prevent self-dealing
- Amounts must be positive and non-zero
- Payment cycles must be valid

### Access Control
- Role-based permissions for all operations
- Only authorized parties can perform specific actions
- Arbiter role is immutable once set

### Fund Safety
- Security deposits are held in contract escrow
- Funds can only be released through defined mechanisms
- No single party can unilaterally access escrowed funds

## Gas Optimization

The contract is optimized for gas efficiency through:
- Pre-wrapped error constants
- Minimal state changes per transaction
- Efficient data structures
- Streamlined validation logic

## Testing Scenarios

### Happy Path Tests
- Complete lease lifecycle from creation to termination
- Multiple rent payment recordings
- Mutual consent termination

### Edge Case Tests
- Invalid input validation
- Unauthorized access attempts
- Dispute resolution scenarios
- Partial deposit splits

### Security Tests
- Self-dealing prevention
- Re-entrancy protection
- Access control verification
- Fund safety validation

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests for new functionality
4. Ensure `clarinet check` passes without warnings
5. Submit a pull request with detailed description

## License

[Add your preferred license here]

## Support

For questions or issues:
- Create an issue in the repository
- Review the Clarity documentation
- Check Stacks community resources

---

**Version**: 1.0.0  
**Clarinet Compatibility**: 0.31.1+  
**Last Updated**: September 2025