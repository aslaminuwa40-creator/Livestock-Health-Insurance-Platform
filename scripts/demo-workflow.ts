import {
  makeContractCall,
  broadcastTransaction,
  StacksTestnet,
  StacksMainnet,
  stringAsciiCV,
  uintCV,
  boolCV
} from '@stacks/transactions';
import {
  createStacksPrivateKey,
  getAddressFromPrivateKey
} from '@stacks/transactions';

// Configuration
const NETWORK = process.env.STACKS_NETWORK === 'mainnet' ? new StacksMainnet() : new StacksTestnet();
const PRIVATE_KEY = process.env.STACKS_PRIVATE_KEY;
const CONTRACT_ADDRESS = process.env.CONTRACT_ADDRESS;

if (!PRIVATE_KEY) {
  console.error('Error: STACKS_PRIVATE_KEY environment variable is required');
  process.exit(1);
}

if (!CONTRACT_ADDRESS) {
  console.error('Error: CONTRACT_ADDRESS environment variable is required');
  process.exit(1);
}

interface ContractCallOptions {
  contractAddress: string;
  contractName: string;
  functionName: string;
  functionArgs: any[];
  senderKey: string;
}

async function callContract(options: ContractCallOptions): Promise<string> {
  const txOptions = {
    contractAddress: options.contractAddress,
    contractName: options.contractName,
    functionName: options.functionName,
    functionArgs: options.functionArgs,
    senderKey: options.senderKey,
    network: NETWORK,
    fee: 5000,
  };

  const transaction = await makeContractCall(txOptions);
  const response = await broadcastTransaction(transaction, NETWORK);
  
  if (response.error) {
    console.error(`❌ Error calling ${options.contractName}.${options.functionName}:`, response.error);
    throw new Error(response.error);
  }
  
  console.log(`✅ Called ${options.contractName}.${options.functionName} successfully!`);
  console.log(`   Transaction ID: ${response.txid}`);
  
  return response.txid;
}

async function waitForConfirmation(seconds: number = 30) {
  console.log(`⏳ Waiting ${seconds} seconds for transaction confirmation...`);
  await new Promise(resolve => setTimeout(resolve, seconds * 1000));
}

async function demoWorkflow() {
  console.log('🚀 Starting Livestock Health Insurance Platform Demo Workflow...\n');
  
  const privateKey = createStacksPrivateKey(PRIVATE_KEY);
  const address = getAddressFromPrivateKey(privateKey, NETWORK.version);
  
  console.log(`📍 Demo Account: ${address}`);
  console.log(`🌐 Network: ${NETWORK.isMainnet() ? 'Mainnet' : 'Testnet'}\n`);

  try {
    // Step 1: Register Data Source for Disease Oracle (Admin only)
    console.log('🏥 Step 1: Registering Government Data Source...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'disease-outbreak-oracle',
      functionName: 'register-data-source',
      functionArgs: [
        stringAsciiCV('VET_DEPT_001'),
        stringAsciiCV('State Veterinary Department'),
        stringAsciiCV('government'),
        uintCV(5),
        stringAsciiCV('contact@vetdept.gov')
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 2: Register Animal with IoT Device
    console.log('🐄 Step 2: Registering Animal with IoT Device...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'animal-health-monitor',
      functionName: 'register-animal',
      functionArgs: [
        stringAsciiCV('COW001'),
        stringAsciiCV('DEVICE001'),
        stringAsciiCV('cattle'),
        uintCV(24), // 2 years old
        uintCV(500), // 500kg
        stringAsciiCV('wearable-collar'),
        stringAsciiCV('FarmTech'),
        stringAsciiCV('v2.1.0')
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 3: Create Insurance Policy
    console.log('📋 Step 3: Creating Insurance Policy...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'mortality-claims-processor',
      functionName: 'create-policy',
      functionArgs: [
        stringAsciiCV('COW001'),
        uintCV(1000000), // 1 STX coverage
        uintCV(2), // Standard coverage
        uintCV(52560) // ~1 year duration
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 4: Collect Premium Payment
    console.log('💰 Step 4: Collecting Premium Payment...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'mortality-claims-processor',
      functionName: 'collect-premium',
      functionArgs: [
        uintCV(1), // Policy ID
        uintCV(50000) // Premium amount
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 5: Update Health Data (Simulate IoT Device)
    console.log('📊 Step 5: Updating Health Data from IoT Device...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'animal-health-monitor',
      functionName: 'update-health-data',
      functionArgs: [
        stringAsciiCV('COW001'),
        uintCV(75), // Heart rate
        uintCV(385), // Body temperature
        uintCV(450), // Activity level
        uintCV(300), // Rumination time
        uintCV(5000), // Steps count
        uintCV(100), // Location X
        uintCV(200) // Location Y
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 6: Report Disease Outbreak
    console.log('🦠 Step 6: Reporting Disease Outbreak...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'disease-outbreak-oracle',
      functionName: 'report-disease-outbreak',
      functionArgs: [
        stringAsciiCV('Foot and Mouth Disease'),
        stringAsciiCV('Region A'),
        uintCV(100), // Location X
        uintCV(200), // Location Y
        uintCV(3), // Severity HIGH
        stringAsciiCV('cattle,sheep'),
        uintCV(15), // Confirmed cases
        uintCV(8), // Suspected cases
        stringAsciiCV('VET_DEPT_001')
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 7: Update Health Data (Declining Health)
    console.log('📉 Step 7: Updating Health Data (Declining Health)...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'animal-health-monitor',
      functionName: 'update-health-data',
      functionArgs: [
        stringAsciiCV('COW001'),
        uintCV(45), // Low heart rate
        uintCV(370), // Low temperature
        uintCV(100), // Low activity
        uintCV(600), // High rumination time
        uintCV(1000), // Low steps
        uintCV(100), // Location X
        uintCV(200) // Location Y
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 8: Report Animal Mortality
    console.log('💀 Step 8: Reporting Animal Mortality...');
    await callContract({
      contractAddress: CONTRACT_ADDRESS,
      contractName: 'mortality-claims-processor',
      functionName: 'report-mortality',
      functionArgs: [
        uintCV(1), // Policy ID
        stringAsciiCV('COW001'),
        stringAsciiCV('disease'),
        uintCV(1000) // Death timestamp
      ],
      senderKey: PRIVATE_KEY
    });
    await waitForConfirmation();

    // Step 9: Process Claim (Automatic)
    // Note: The claim processing is automatically triggered in report-mortality
    console.log('⚖️ Step 9: Claim Processing Completed Automatically');

    console.log('\n🎉 Demo Workflow Completed Successfully!');
    console.log('\n📋 Workflow Summary:');
    console.log('   1. ✅ Government data source registered');
    console.log('   2. ✅ Animal registered with IoT device');
    console.log('   3. ✅ Insurance policy created');
    console.log('   4. ✅ Premium payment collected');
    console.log('   5. ✅ Initial health data recorded');
    console.log('   6. ✅ Disease outbreak reported');
    console.log('   7. ✅ Declining health data recorded');
    console.log('   8. ✅ Mortality reported and claim processed');
    
    console.log('\n📊 Next Steps:');
    console.log('   • Check contract states using read-only functions');
    console.log('   • Verify claim status and payout amount');
    console.log('   • Review health score trends and alerts');
    console.log('   • Examine outbreak correlation with mortality');
    
  } catch (error) {
    console.error('❌ Demo workflow failed:', error);
    process.exit(1);
  }
}

async function demonstrateReadOnlyFunctions() {
  console.log('\n📖 Demonstrating Read-Only Functions...\n');

  // Note: Read-only functions require different approach (using Stacks API or Clarinet console)
  console.log('📋 Available Read-Only Functions:');
  console.log('\nAnimal Health Monitor:');
  console.log('   • get-animal-info');
  console.log('   • get-device-info');
  console.log('   • get-health-status');
  console.log('   • get-platform-stats');

  console.log('\nDisease Outbreak Oracle:');
  console.log('   • get-outbreak-info');
  console.log('   • get-risk-level');
  console.log('   • get-data-source-info');
  console.log('   • get-oracle-stats');

  console.log('\nMortality Claims Processor:');
  console.log('   • get-policy-info');
  console.log('   • get-claim-info');
  console.log('   • get-contract-stats');

  console.log('\n💡 Use Clarinet console or Stacks API to call these functions:');
  console.log('   clarinet console');
  console.log('   (contract-call? .animal-health-monitor get-animal-info \"COW001\")');
}

async function main() {
  const command = process.argv[2];
  
  if (command === 'workflow') {
    await demoWorkflow();
  } else if (command === 'read-only') {
    await demonstrateReadOnlyFunctions();
  } else {
    console.log('🔧 Usage:');
    console.log('   npm run demo:workflow  - Run full workflow demonstration');
    console.log('   npm run demo:read-only - Show read-only function examples');
    console.log('\n📋 Environment Variables Required:');
    console.log('   STACKS_PRIVATE_KEY - Your Stacks private key');
    console.log('   CONTRACT_ADDRESS - Deployed contract address');
    console.log('   STACKS_NETWORK - "mainnet" or "testnet" (default: testnet)');
  }
}

// Handle command line execution
if (require.main === module) {
  main().catch(console.error);
}

export { demoWorkflow, demonstrateReadOnlyFunctions };