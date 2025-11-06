# Streaming Payroll System

A decentralized payroll system built on Stacks blockchain that enables per-second salary streaming with instant withdrawals and automated tax withholding.

## Overview

The Streaming Payroll System revolutionizes traditional payroll by enabling continuous, real-time payment streams to employees. Instead of waiting for bi-weekly or monthly paychecks, employees earn their salary every second and can withdraw their accrued balance instantly at any time.

## Key Features

### Real-Time Salary Streaming
- **Per-Second Accrual**: Employees earn their salary continuously, calculated and accrued every second
- **Flexible Stream Configuration**: Employers can set up custom payment streams with specific start dates, end dates, and hourly/annual rates
- **Multiple Active Streams**: Support for managing multiple concurrent salary streams per employee

### Instant Withdrawals
- **On-Demand Access**: Employees can claim their accrued balance at any time without waiting for payday
- **Automated Tax Withholding**: Tax percentages are automatically calculated and withheld during withdrawal
- **Transparent Balance Tracking**: Real-time visibility into accrued earnings and available balance

### Smart Contract Architecture

The system consists of two core smart contracts:

#### 1. Stream Scheduler (`stream-scheduler.clar`)
Manages the configuration and lifecycle of salary streams:
- Create new salary streams with defined parameters (employee, rate, start/end dates)
- Update existing stream configurations
- Pause and resume streams as needed
- Calculate real-time accrued balances based on elapsed time
- Track stream metadata and status

#### 2. Withdrawal Vault (`withdrawal-vault.clar`)
Handles the secure withdrawal and tax withholding process:
- Process instant withdrawal requests from employees
- Automatically calculate and deduct applicable taxes
- Maintain withdrawal history and audit trails
- Manage vault balances and fund allocation
- Support configurable tax rates per jurisdiction

## Use Cases

- **Startups & Tech Companies**: Offer modern payment flexibility to attract talent
- **Gig Economy Platforms**: Enable instant earnings for freelancers and contractors
- **International Teams**: Streamline cross-border payments with blockchain efficiency
- **Financial Wellness**: Give employees better cash flow control and reduce reliance on payday loans

## Technical Architecture

Built using Clarity smart contracts on the Stacks blockchain, the system ensures:
- **Security**: Immutable payment logic and transparent transaction history
- **Reliability**: Decentralized infrastructure with no single point of failure
- **Efficiency**: Minimal transaction fees for continuous streaming calculations
- **Compliance**: Built-in tax withholding mechanisms for regulatory adherence

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd Streaming-Payroll-System
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Contract Interactions

### Creating a Salary Stream
Employers call the stream-scheduler contract to set up a new payment stream with employee address, rate, and duration.

### Checking Accrued Balance
Employees can query their current accrued balance at any time through read-only functions.

### Withdrawing Funds
Employees initiate withdrawal transactions through the withdrawal-vault, which automatically processes tax withholding.

## Security Considerations

- All fund transfers require proper authorization
- Tax calculations are transparent and auditable
- Stream modifications are logged immutably on-chain
- Access controls ensure only authorized parties can modify streams

## Future Enhancements

- Multi-token support (STX, stablecoins, etc.)
- Advanced tax jurisdiction handling
- Payroll analytics and reporting dashboards
- Integration with traditional accounting systems
- Automated compliance reporting

## License

MIT License

## Contributing

Contributions are welcome! Please submit pull requests or open issues for bugs and feature requests.

## Support

For questions and support, please open an issue in the repository.
