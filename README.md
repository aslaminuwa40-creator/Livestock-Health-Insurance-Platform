# Livestock Health Insurance Platform

## Overview

The Livestock Health Insurance Platform is an innovative IoT-enabled insurance solution that leverages health monitoring devices and disease outbreak data to provide comprehensive coverage for livestock. This blockchain-based system automates claim processing and provides real-time health insights to farmers and insurance providers.

## Architecture

The platform consists of three interconnected smart contracts:

### 1. Animal Health Monitor (`animal-health-monitor`)
- **Purpose**: IoT wearable integration for livestock vital signs and behavior monitoring
- **Features**:
  - Real-time health data collection from IoT wearable devices
  - Vital sign monitoring (heart rate, temperature, activity levels)
  - Behavioral pattern analysis and anomaly detection
  - Health score calculation and trending
  - Early warning systems for health deterioration

### 2. Disease Outbreak Oracle (`disease-outbreak-oracle`)
- **Purpose**: Integration with veterinary databases and government health alerts for disease tracking
- **Features**:
  - External data source integration and validation
  - Real-time disease outbreak alerts and mapping
  - Geographic risk zone assessment
  - Predictive analytics for disease spread patterns
  - Risk assessment based on geographical proximity

### 3. Mortality Claims Processor (`mortality-claims-processor`)
- **Purpose**: Automated claim processing for livestock mortality based on health metrics and outbreak data
- **Features**:
  - Policy management and premium collection
  - Automated claim triggering based on parametric conditions
  - Multi-source claim validation using health and outbreak data
  - Transparent payout calculation and distribution
  - Comprehensive audit trail maintenance

## Technology Stack

- **Blockchain**: Stacks Network
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing Framework**: Vitest with Clarinet SDK
- **IoT Integration**: Health monitoring sensors and devices
- **Data Sources**: Veterinary databases, weather APIs, disease outbreak feeds
- **Cross-Contract Integration**: Real-time data verification between contracts

## Key Features

### IoT Health Monitoring
- Continuous monitoring of livestock vital signs
- Temperature, heart rate, activity level tracking
- Early disease detection through pattern analysis
- Automated alerts for health anomalies

### Automated Insurance Processing
- Smart contract-based policy management
- Automated claim triggering based on predefined conditions
- Real-time payout processing
- Transparent and immutable claim records

### Disease Outbreak Integration
- Real-time disease outbreak data integration
- Geographic correlation with insured livestock
- Automatic policy adjustments during outbreaks
- Preventive measure recommendations

### Weather-Based Claims
- Extreme weather event detection
- Automatic claim processing for weather-related losses
- Historical weather data analysis
- Climate risk assessment

## Smart Contract Functions

### Animal Health Monitor
- `register-animal`: Register a new animal with IoT wearable device
- `update-health-data`: Update health metrics from IoT sensors
- `get-health-status`: Retrieve current health status and trends
- `calculate-health-score`: Calculate comprehensive health score
- `set-health-thresholds`: Configure alert thresholds for vital signs

### Disease Outbreak Oracle
- `report-disease-outbreak`: Report disease outbreak in geographical area
- `update-outbreak-status`: Update existing outbreak information
- `get-risk-level`: Get disease risk level for specific location
- `register-data-source`: Register external veterinary data sources
- `validate-outbreak-data`: Validate incoming outbreak information

### Mortality Claims Processor
- `create-policy`: Create new insurance policy for livestock
- `report-mortality`: Report animal death for claim processing
- `process-claim`: Automated claim validation and processing
- `verify-cause-of-death`: Verify mortality cause using health and outbreak data
- `calculate-payout`: Calculate insurance payout based on policy terms
- `collect-premium`: Process premium payments from policyholders

## Installation and Setup

1. **Prerequisites**
   - Clarinet CLI installed
   - Node.js and npm/yarn
   - Git

2. **Clone Repository**
   ```bash
   git clone https://github.com/abdullahiawwal9088-ai/Livestock-Health-Insurance-Platform.git
   cd Livestock-Health-Insurance-Platform
   ```

3. **Install Dependencies**
   ```bash
   npm install
   ```

4. **Run Tests**
   ```bash
   npm test
   # or with coverage
   npm run test:report
   ```

5. **Check Contract Syntax**
   ```bash
   npm run check
   # or
   clarinet check
   ```

6. **Deploy Contracts**
   ```bash
   # Set up environment variables
   cp .env.example .env
   # Edit .env with your private key and settings
   
   # Deploy to testnet
   npm run deploy
   ```

7. **Run Demo Workflow**
   ```bash
   # After deployment, run the demo
   npm run demo:workflow
   ```

## Usage Examples

### Registering an Animal
```clarity
(contract-call? .animal-health-oracle register-animal 
  "cow-001" 
  "IoT-device-123" 
  u1000000) ;; 1 STX insurance value
```

### Creating Insurance Policy
```clarity
(contract-call? .mortality-claim-processor create-policy 
  "cow-001" 
  u1000000 ;; 1 STX coverage
  u12) ;; 12 month term
```

### Processing Mortality Claim
```clarity
(contract-call? .mortality-claim-processor report-mortality 
  "cow-001" 
  "disease" 
  block-height)
```

## API Integration

### IoT Device Integration
- RESTful API endpoints for health data submission
- WebSocket connections for real-time monitoring
- Device authentication and security protocols

### External Data Sources
- Weather API integration for extreme weather detection
- Veterinary database connections for disease information
- Government agricultural data feeds

## Security Features

- Multi-signature wallet support for large payouts
- Fraud detection algorithms
- Immutable audit trail on blockchain
- Encrypted IoT device communications
- Role-based access control

## Business Model

### For Farmers
- Reduced insurance premiums through IoT monitoring
- Early disease detection and prevention
- Automated claim processing
- Transparent policy terms and payouts

### For Insurance Companies
- Reduced fraud through automated verification
- Better risk assessment through real-time data
- Lower operational costs through automation
- Improved customer satisfaction

## Roadmap

### Phase 1 (Current)
- Basic IoT integration
- Simple mortality claim processing
- Core smart contract deployment

### Phase 2
- Advanced analytics and ML integration
- Mobile app for farmers
- Integration with more IoT device types

### Phase 3
- Multi-species support
- International expansion
- Advanced predictive analytics

## Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/new-feature`)
3. Commit changes (`git commit -am 'Add new feature'`)
4. Push to branch (`git push origin feature/new-feature`)
5. Create Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

For support and questions:
- Create an issue in the GitHub repository
- Contact the development team
- Join our community discussions

## Disclaimer

This platform is designed for demonstration purposes. Please consult with legal and financial advisors before implementing in production environments. Livestock insurance regulations vary by jurisdiction.