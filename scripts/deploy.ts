import { 
  makeContractDeploy,
  broadcastTransaction,
  StacksTestnet,
  StacksMainnet
} from '@stacks/transactions';
import { 
  createStacksPrivateKey,
  getPublicKeyFromPrivate,
  getAddressFromPrivateKey
} from '@stacks/transactions';
import * as fs from 'fs';
import * as path from 'path';

// Configuration
const NETWORK = process.env.STACKS_NETWORK === 'mainnet' ? new StacksMainnet() : new StacksTestnet();
const PRIVATE_KEY = process.env.STACKS_PRIVATE_KEY;

if (!PRIVATE_KEY) {
  console.error('Error: STACKS_PRIVATE_KEY environment variable is required');
  process.exit(1);
}

// Contract deployment configuration
const CONTRACTS = [
  {
    name: 'animal-health-monitor',
    path: 'contracts/animal-health-monitor.clar'
  },
  {
    name: 'disease-outbreak-oracle', 
    path: 'contracts/disease-outbreak-oracle.clar'
  },
  {
    name: 'mortality-claims-processor',
    path: 'contracts/mortality-claims-processor.clar'
  }
];

async function deployContract(contractName: string, contractPath: string): Promise<string> {
  console.log(`\n📄 Deploying contract: ${contractName}`);
  
  // Read contract source code
  const contractSource = fs.readFileSync(path.resolve(contractPath), 'utf8');
  
  // Create deployment transaction
  const txOptions = {
    contractName,
    codeBody: contractSource,
    senderKey: PRIVATE_KEY,
    network: NETWORK,
    fee: 10000, // Adjust fee as needed
  };

  const transaction = await makeContractDeploy(txOptions);
  
  // Broadcast transaction
  const response = await broadcastTransaction(transaction, NETWORK);
  
  if (response.error) {
    console.error(`❌ Error deploying ${contractName}:`, response.error);
    throw new Error(response.error);
  }
  
  console.log(`✅ ${contractName} deployed successfully!`);
  console.log(`   Transaction ID: ${response.txid}`);
  console.log(`   Network: ${NETWORK.isMainnet() ? 'Mainnet' : 'Testnet'}`);
  
  return response.txid;
}

async function deployAllContracts() {
  console.log('🚀 Starting Livestock Health Insurance Platform deployment...\n');
  
  const privateKey = createStacksPrivateKey(PRIVATE_KEY);
  const address = getAddressFromPrivateKey(privateKey, NETWORK.version);
  
  console.log(`📍 Deployer Address: ${address}`);
  console.log(`🌐 Network: ${NETWORK.isMainnet() ? 'Mainnet' : 'Testnet'}`);
  console.log(`💰 Fee per contract: 10,000 μSTX\n`);

  const deploymentResults: { [key: string]: string } = {};

  try {
    // Deploy contracts in dependency order
    for (const contract of CONTRACTS) {
      const txid = await deployContract(contract.name, contract.path);
      deploymentResults[contract.name] = txid;
      
      // Wait between deployments to avoid nonce conflicts
      console.log('⏳ Waiting 30 seconds before next deployment...');
      await new Promise(resolve => setTimeout(resolve, 30000));
    }

    // Save deployment results
    const deploymentInfo = {
      network: NETWORK.isMainnet() ? 'mainnet' : 'testnet',
      deployer: address,
      timestamp: new Date().toISOString(),
      contracts: deploymentResults
    };

    const outputPath = `deployments/${NETWORK.isMainnet() ? 'mainnet' : 'testnet'}-deployment.json`;
    
    // Create deployments directory if it doesn't exist
    const deploymentDir = path.dirname(outputPath);
    if (!fs.existsSync(deploymentDir)) {
      fs.mkdirSync(deploymentDir, { recursive: true });
    }
    
    fs.writeFileSync(outputPath, JSON.stringify(deploymentInfo, null, 2));

    console.log('\n🎉 All contracts deployed successfully!');
    console.log('📋 Deployment Summary:');
    Object.entries(deploymentResults).forEach(([name, txid]) => {
      console.log(`   • ${name}: ${txid}`);
    });
    console.log(`\n📁 Deployment info saved to: ${outputPath}`);
    
  } catch (error) {
    console.error('\n❌ Deployment failed:', error);
    process.exit(1);
  }
}

async function main() {
  await deployAllContracts();
}

// Handle command line execution
if (require.main === module) {
  main().catch(console.error);
}

export { deployAllContracts, deployContract };