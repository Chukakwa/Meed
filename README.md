# Meed - Reward Distribution & Recompense Management

**Meed** (archaic: *a reward or recompense*) is a sophisticated smart contract built in Clarity for automated reward distribution, user recompense management, and vesting schedules. Designed as a subsidiary contract to complement DeFi staking platforms, Meed provides comprehensive reward optimization and distribution mechanisms.

## Overview

Meed transforms traditional reward distribution by offering multi-pool reward systems, time-based loyalty bonuses, flexible vesting schedules, and automated recompense handling. The contract serves as the backbone for any DeFi platform requiring advanced reward management capabilities.

## Core Features

### Reward Distribution System
- **Multi-Pool Architecture**: Create separate reward pools for different tokens and strategies
- **Time-Based Rewards**: Automatic reward calculation based on staking duration and block progression
- **Dynamic Loyalty Bonuses**: Enhanced rewards for long-term stakers with configurable boost factors
- **Threshold-Based Claims**: Configurable minimum claim amounts to optimize gas efficiency
- **Fee Management**: Automated distribution fee calculation and collection

### Staking Mechanics
- **Flexible Staking**: Stake tokens across multiple pools with customizable weights
- **Weight-Based Distribution**: Proportional reward distribution based on user stake weights
- **Boost Factors**: Additional multipliers for extended staking periods
- **Unstaking Controls**: Secure unstaking with automatic reward updates

### Recompense System
- **User-Initiated Claims**: Submit recompense requests for platform-related losses
- **Admin Approval Workflow**: Secure approval process for legitimate claims
- **Time-Limited Claims**: Automatic expiry system to prevent abuse
- **Transparent Tracking**: Complete audit trail for all recompense activities

### Vesting Schedules
- **Cliff Periods**: Initial lock periods before vesting begins
- **Linear Vesting**: Gradual release of rewards over configurable time periods
- **Partial Claims**: Users can claim vested portions as they become available
- **Flexible Terms**: Customizable vesting parameters per user or reward type

## Smart Contract Architecture

### Data Structures

**Reward Pools**: Independent reward distribution pools with configurable parameters
- Token association and strategy linking
- Block-based reward rates and duration
- Total allocation and distribution tracking
- Creator permissions and pool status

**User Rewards**: Individual user reward tracking across all pools
- Earned and claimed amount tracking
- Multiplier and lock period management
- Vesting schedule integration
- Historical claim data

**Staking Positions**: User staking data for reward calculations
- Stake amounts and weights
- Time-based boost factor calculation
- Last update tracking for accurate reward distribution

**Recompense Claims**: User-submitted claims for platform reimbursement
- Claim amounts and reasoning
- Approval status and timestamps
- Expiry management and claim processing

**Vesting Schedules**: Long-term reward release mechanisms
- Total amounts and vesting progress
- Cliff and vesting period configuration
- Partial claim tracking and availability

### Security Features

**Access Controls**: Multi-level permission system with owner controls and pool creator rights

**Input Validation**: Comprehensive parameter validation across all functions

**Mathematical Safety**: Overflow protection and precision handling in all calculations

**Emergency Controls**: Platform-wide pause mechanism for critical situations

**State Consistency**: Automatic state updates and consistency checks

## Function Reference

### Pool Management

**create-reward-pool**: Deploy new reward pools with custom parameters
- Configure token, strategy, allocation, and reward rates
- Set duration and automatic start/end blocks
- Enable pool creator permissions

**stake-for-rewards**: Join reward pools by staking tokens
- Automatic weight calculation and boost factor assignment
- First-time user initialization
- Stake amount validation and tracking

**unstake-from-rewards**: Exit pool positions with automatic reward updates
- Proportional unstaking with reward preservation
- Balance validation and security checks

### Reward Operations

**update-user-rewards**: Calculate and update individual user rewards
- Time-based reward calculation
- Boost factor application
- Pool distribution tracking

**claim-rewards**: Withdraw earned rewards with fee deduction
- Threshold validation and lock period checks
- Automatic fee calculation
- Distribution tracking and updates

**batch-update-rewards**: Validate batch operations for multiple users
- Pool status verification
- Authorization checks for batch processing

### Recompense Management

**submit-recompense-claim**: File recompense requests
- Amount and reason validation
- Automatic expiry assignment
- Claim ID generation

**approve-recompense-claim**: Admin approval for legitimate claims
- Owner-only authorization
- Status validation and timestamp tracking

**claim-recompense**: Process approved recompense claims
- User authorization and claim validation
- Automatic claim marking and processing

### Vesting Operations

**create-vesting-schedule**: Establish vesting terms for users
- Cliff and vesting period configuration
- Total amount and timeline setup
- Schedule ID generation

**claim-vested-rewards**: Process available vested rewards
- Automatic vesting calculation
- Progressive release handling
- Schedule update and tracking

### Read-Only Functions

**get-reward-pool**: Retrieve complete pool information

**get-user-rewards**: Access user reward data across pools

**get-user-stake**: View staking positions and weights

**get-claimable-rewards**: Calculate available reward amounts

**get-recompense-claim**: Access recompense claim details

**get-vesting-schedule**: View vesting arrangement details

**get-vested-amount**: Calculate currently vested amounts

**get-reward-snapshot**: Access historical reward data

### Administrative Functions

**set-distribution-fee**: Configure platform distribution fees

**set-min-claim-threshold**: Adjust minimum claim amounts

**toggle-emergency-pause**: Enable/disable emergency halt

**toggle-vesting-enabled**: Control vesting functionality

**deactivate-reward-pool**: Disable specific reward pools

## Integration Guide

### AutoStake Platform Integration

Meed integrates seamlessly with AutoStake contracts through:
- **Strategy ID Linking**: Connect reward pools to AutoStake strategies
- **Automated Reward Distribution**: Trigger reward updates from AutoStake compound operations
- **Cross-Contract Communication**: Share user positions and reward data

### Custom Integration

Implement custom integrations by:
- **Pool Creation**: Deploy reward pools for your specific tokens and strategies
- **User Management**: Integrate staking and unstaking calls with your platform logic
- **Reward Processing**: Automate reward updates and distribution through your application logic

## Configuration Parameters

### System Settings
- **Distribution Fee**: Platform fee percentage (basis points)
- **Minimum Claim Threshold**: Smallest claimable amount
- **Emergency Pause Status**: Platform-wide halt capability
- **Vesting Enable Status**: Vesting functionality toggle

### Pool-Specific Settings
- **Reward Rate**: Tokens distributed per block
- **Duration**: Pool operational period in blocks
- **Token Association**: Specific token for pool rewards
- **Strategy Linking**: Connection to external strategy systems

### User-Level Settings
- **Multipliers**: Individual reward boost factors
- **Lock Periods**: Custom reward lock durations
- **Vesting Terms**: Personalized vesting schedules
- **Boost Factors**: Time-based loyalty bonuses

## Deployment Considerations

### Gas Optimization
- **Batch Operations**: Use batch functions for multiple user updates
- **Threshold Management**: Configure claim thresholds to reduce transaction frequency
- **Update Frequency**: Balance reward accuracy with gas costs

### Security Considerations
- **Owner Key Management**: Secure storage of contract owner credentials
- **Emergency Procedures**: Establish clear emergency response protocols
- **Upgrade Planning**: Consider proxy patterns for future contract updates

