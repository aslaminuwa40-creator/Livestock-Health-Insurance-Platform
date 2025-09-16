# Frontend Demo Interface

This is a web-based demonstration interface for the Livestock Health Insurance Platform. It provides an interactive way to explore the platform's features without needing to deploy smart contracts.

## Features

- **Dashboard**: Overview of platform statistics and health alerts
- **Animal Registration**: Register animals with IoT devices
- **Health Monitoring**: Simulate IoT health data updates and monitoring
- **Insurance Management**: Create policies and process premium payments
- **Outbreak Tracking**: Report and monitor disease outbreaks
- **Claims Processing**: Report mortality and process automated claims

## Getting Started

1. **Open the Demo**:
   ```bash
   # Simply open index.html in your web browser
   # Or serve it with a local server:
   
   # Using Python
   python -m http.server 8000
   
   # Using Node.js (http-server)
   npx http-server
   
   # Using Live Server (VSCode extension)
   # Right-click index.html and select "Open with Live Server"
   ```

2. **Navigate to**: `http://localhost:8000` (if using a local server)

## Demo Workflow

1. **Start with Dashboard**: View the platform overview
2. **Register Animal**: Add a new animal with IoT device
3. **Monitor Health**: Update health data and view scores
4. **Create Policy**: Set up insurance coverage
5. **Pay Premium**: Process premium payments
6. **Report Outbreak**: Add disease outbreak data
7. **Report Mortality**: Submit a mortality claim
8. **View Results**: See automated claim processing

## Demo Data

The interface starts with sample data:
- One registered animal (COW001)
- Simulated health monitoring
- Interactive forms for all platform functions

## Technical Notes

- **Frontend Only**: This is a demonstration interface using JavaScript
- **No Blockchain**: Simulates smart contract interactions
- **Local Storage**: All data is stored in browser memory
- **Responsive**: Works on desktop and mobile devices

## Production Integration

In a production environment, this interface would:
- Connect to deployed smart contracts via Stacks.js
- Integrate with real IoT devices via APIs
- Use actual veterinary databases
- Process real transactions and payments

## Files

- `index.html` - Main interface with all tabs and forms
- `app.js` - JavaScript logic for demo functionality
- `README.md` - This documentation file

## Browser Compatibility

- Modern browsers with ES6+ support
- Chrome, Firefox, Safari, Edge (latest versions)
- Mobile browsers supported