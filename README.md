
## Overview

This smart contract enables festival organizers to manage vendor permits through an immutable, transparent blockchain system. Each permit is represented as an NFT, providing vendors with a verifiable digital credential while giving organizers complete control over permit issuance and validation.

## Core Features

### Vendor Registration
- Vendors submit application with business name, category, and contact info
- Each vendor receives unique registration ID
- Multiple applications supported per principal

### Permit Payment & Issuance
- Configurable permit fees in microSTX
- Payment triggers automatic permit NFT minting
- Unique permit ID tied to vendor registration
- Expiration dates enforced at issuance

### Permit Validation
- Real-time permit status verification
- Check permit ownership and expiration
- Validate vendor credentials on-site

### Administrative Controls
- Owner-only permit fee adjustments
- Permit expiration management
- Emergency permit revocation
- Platform fee withdrawal

## Contract Functions

### Public Functions

**register-vendor**
- Submit vendor application with required details
- Returns: vendor registration ID
- Cost: Free registration

**purchase-permit**
- Pay permit fee and receive NFT
- Requires: Valid vendor registration
- Returns: permit token ID

**validate-permit**
- Check if permit is active and valid
- Returns: boolean status

**get-vendor-details**
- Retrieve vendor information by registration ID
- Returns: vendor data map

**get-permit-info**
- Fetch permit details by token ID
- Returns: permit data with expiration

### Admin Functions

**set-permit-fee**
- Update cost of vendor permits
- Owner only

**revoke-permit**
- Invalidate specific permit NFT
- Owner only

**withdraw-fees**
- Transfer collected fees to owner
- Owner only

## Data Structures

### Vendor Registration
- Registration ID (uint)
- Business name (string-ascii 100)
- Vendor category (string-ascii 50)
- Contact information (string-ascii 100)
- Principal address
- Registration timestamp

### Permit NFT
- Token ID (uint)
- Linked vendor registration
- Issue date
- Expiration date
- Active status

## Technical Details

- Written in Clarity smart contract language
- Implements SIP-009 NFT standard
- No external dependencies or cross-contract calls
- All data stored on-chain

## Setup & Deployment

```bash
# Check contract syntax
clarinet check

# Run test suite
npm test

# Deploy to testnet
clarinet deploy --testnet
```

## Use Cases

- Food festival vendor management
- Craft fair booth assignments
- Street market permit tracking
- Event exhibitor verification
- Pop-up market licensing

## Security Considerations

- Only contract owner can modify fees and revoke permits
- Permit ownership verified through NFT ownership
- Expiration dates immutably set at issuance
- All permit status changes logged on-chain

## License

MIT
