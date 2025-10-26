# CloudCredits - Tokenized Cloud Infrastructure Invoices

A comprehensive smart contract built on the Stacks blockchain using Clarity for tokenizing and managing cloud infrastructure provider invoices.

## Overview

CloudCredits enables cloud infrastructure providers to tokenize enterprise client invoices on the blockchain, creating a transparent, verifiable, and efficient payment system. The contract supports the complete invoice lifecycle from creation to payment, including advanced features like partial payments, invoice transfers, and dispute resolution.

## Features

### Core Functionality

- **Invoice Tokenization**: Convert traditional invoices into blockchain-based tokens
- **Provider Registration**: Managed registration system for cloud service providers
- **Invoice Approval Workflow**: Client approval required before payment processing
- **Payment Processing**: Secure on-chain payment with automatic fee distribution
- **Partial Payments**: Support for installment-based payment plans
- **Invoice Transfers**: Enable invoice factoring and secondary market trading
- **Dispute Resolution**: Built-in mechanism for handling payment disputes

### Advanced Features

- **Early Payment Discounts**: Configurable discount percentages per invoice
- **Platform Fee System**: Automatic fee calculation and distribution (default 2.5%)
- **Payment History Tracking**: Complete audit trail of all payments
- **Transfer History**: Full record of invoice ownership changes
- **Provider Statistics**: Track total invoices and revenue per provider
- **Document Verification**: Invoice hash storage for external document validation
- **Off-chain Payment Recording**: Mark invoices as paid for external payments

## Contract Architecture

### Data Structures

#### Invoices
Each invoice contains:
- Provider and client principals
- Amount and remaining balance
- Service description (256 characters)
- Issue date and due date
- Payment status flags (paid, approved, disputed)
- Discount percentage
- Payment timestamp
- Document hash for verification

#### Provider Registry
Tracks registered providers with:
- Company name
- Registration date
- Total invoices created
- Total revenue processed
- Active status

#### Payment Records
Maintains payment history including:
- Payer principal
- Payment amount
- Timestamp

#### Transfer History
Records all invoice ownership changes with:
- Previous owner
- New owner
- Transfer timestamp

## Installation

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for deployment
- Node.js (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd Cloud-Credits
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
npm test
```

## Usage

### For Cloud Providers

#### 1. Register as a Provider
```clarity
(contract-call? .cloud-credits register-provider "Your Company Name")
```

#### 2. Create an Invoice
```clarity
(contract-call? .cloud-credits create-invoice
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; client address
    u1000000                                        ;; amount in microSTX
    "Cloud hosting services - January 2025"         ;; description
    u1000                                            ;; due date (block height)
    0x1234...                                        ;; invoice hash
    u500                                             ;; discount (5%)
)
```

#### 3. Transfer Invoice (Optional)
```clarity
(contract-call? .cloud-credits transfer-invoice
    u1                                               ;; invoice ID
    'ST2PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; new owner
)
```

#### 4. Mark as Paid Off-chain
```clarity
(contract-call? .cloud-credits mark-paid-offchain u1)
```

### For Clients

#### 1. Approve Invoice
```clarity
(contract-call? .cloud-credits approve-invoice u1)
```

#### 2. Pay Full Amount
```clarity
(contract-call? .cloud-credits pay-invoice u1)
```

#### 3. Make Partial Payment
```clarity
(contract-call? .cloud-credits partial-payment u1 u500000)
```

#### 4. Raise Dispute
```clarity
(contract-call? .cloud-credits raise-dispute
    u1
    "Services not delivered as specified"
)
```

### Query Functions

#### Get Invoice Details
```clarity
(contract-call? .cloud-credits get-invoice u1)
```

#### Check Invoice Status
```clarity
(contract-call? .cloud-credits get-invoice-status u1)
```

#### View Payment History
```clarity
(contract-call? .cloud-credits get-invoice-payments u1)
```

#### Check if Overdue
```clarity
(contract-call? .cloud-credits is-invoice-overdue u1)
```

#### Get Provider Statistics
```clarity
(contract-call? .cloud-credits get-provider-stats 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Security Features

### Access Control
- Only registered, active providers can create invoices
- Only invoice clients can approve and pay invoices
- Only providers can transfer their own invoices
- Only contract owner can resolve disputes and modify platform settings

### Payment Safety
- Invoices must be approved before payment
- Disputed invoices cannot be paid
- Already paid invoices cannot be paid again
- Partial payments cannot exceed remaining balance

### Data Integrity
- Invoice hashes for document verification
- Complete audit trail for payments and transfers
- Immutable invoice creation records

## Error Codes

- `u100`: Owner-only operation
- `u101`: Invoice not found
- `u102`: Unauthorized access
- `u103`: Invoice already paid
- `u104`: Invalid amount
- `u105`: Invoice not approved
- `u106`: Invoice already approved
- `u107`: Invoice disputed
- `u108`: Invalid discount percentage
- `u109`: Cannot transfer paid invoice
- `u110`: Provider not registered

## Fee Structure

### Platform Fee
- Default: 2.5% (250 basis points)
- Maximum: 10% (1000 basis points)
- Adjustable by contract owner

### Early Payment Discounts
- Maximum: 10% (1000 basis points)
- Set per invoice by provider
- Applied automatically during payment calculation

## Administrative Functions

### Update Platform Fee
```clarity
(contract-call? .cloud-credits set-platform-fee u300)  ;; Set to 3%
```

### Deactivate Provider
```clarity
(contract-call? .cloud-credits deactivate-provider 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Resolve Dispute
```clarity
(contract-call? .cloud-credits resolve-dispute u1)
```

## Testing

The contract includes comprehensive test coverage for:
- Provider registration and management
- Invoice creation and validation
- Payment processing (full and partial)
- Approval workflows
- Transfer mechanisms
- Dispute handling
- Fee calculations
- Access control

Run tests with:
```bash
clarinet test
npm test
```

## Deployment

### Testnet Deployment
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment
```bash
clarinet deployments apply --mainnet
```

## Use Cases

### Invoice Factoring
Providers can transfer unpaid invoices to factoring companies for immediate liquidity.

### Payment Plans
Clients can make partial payments over time while maintaining full transparency.

### Dispute Management
Built-in dispute resolution protects both providers and clients.

### Audit Compliance
Complete payment history and transfer records for regulatory compliance.

### Cross-border Payments
Blockchain-based payments eliminate traditional banking friction.

## Limitations

- Maximum 200 invoices per provider/client tracked in lists
- Maximum 20 payment records per invoice
- Maximum 10 transfer records per invoice
- Service description limited to 256 characters
- Dispute reason limited to 500 characters

## Best Practices

### For Providers
- Always verify client principal addresses
- Set reasonable due dates based on block height
- Include comprehensive service descriptions
- Store invoice hashes for dispute resolution
- Monitor invoice status regularly

### For Clients
- Review invoices carefully before approval
- Pay before due date to avoid overdue status
- Keep records of invoice hashes for verification
- Use dispute mechanism for legitimate concerns

### For Platform Operators
- Monitor platform fee percentage for competitiveness
- Respond promptly to dispute resolutions
- Regularly audit provider statistics
- Maintain platform security best practices

## Future Enhancements

Potential improvements for future versions:
- Multi-token payment support (different cryptocurrencies)
- Automated recurring invoice generation
- Integration with off-chain invoice management systems
- Advanced analytics and reporting
- Escrow functionality for disputed payments
- Multi-signature approvals for enterprise clients

## Contributing

Contributions are welcome. Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the MIT License.

## Support

For issues, questions, or suggestions:
- Open an issue on GitHub
- Review the documentation
- Check existing closed issues for solutions

## Acknowledgments

Built on the Stacks blockchain using the Clarity smart contract language.
