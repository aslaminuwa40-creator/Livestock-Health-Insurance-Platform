// Livestock Health Insurance Platform Demo App

// Application state
let appState = {
    registeredAnimals: [],
    activePolicies: [],
    healthData: {},
    outbreaks: [],
    claims: [],
    currentUser: 'demo-user-address'
};

// Initialize the application
document.addEventListener('DOMContentLoaded', function() {
    console.log('🚀 Livestock Health Insurance Platform Demo Initialized');
    initializeDemo();
    updateDashboard();
    
    // Set up form event listeners
    setupFormHandlers();
    
    // Load demo data
    loadDemoData();
});

function initializeDemo() {
    // Initialize with some demo data
    appState.registeredAnimals = [
        {
            id: 'COW001',
            deviceId: 'DEVICE001',
            species: 'cattle',
            age: 24,
            weight: 500,
            status: 'active',
            healthScore: 85,
            trend: 'stable'
        }
    ];
    
    updateAnimalSelectors();
}

function loadDemoData() {
    // Simulate loading platform statistics
    setTimeout(() => {
        updateStatistic('totalAnimals', appState.registeredAnimals.length);
        updateStatistic('totalPolicies', appState.activePolicies.length);
        updateStatistic('totalClaims', appState.claims.length);
        updateStatistic('activeOutbreaks', appState.outbreaks.length);
    }, 1000);
}

// Tab navigation
function showTab(tabName) {
    // Hide all tab contents
    const tabContents = document.querySelectorAll('.tab-content');
    tabContents.forEach(content => content.classList.remove('active'));
    
    // Remove active class from all tab buttons
    const tabButtons = document.querySelectorAll('.tab-button');
    tabButtons.forEach(button => button.classList.remove('active'));
    
    // Show selected tab content
    document.getElementById(tabName).classList.add('active');
    
    // Add active class to clicked button
    event.target.classList.add('active');
    
    // Update tab-specific data
    if (tabName === 'dashboard') {
        updateDashboard();
    } else if (tabName === 'health') {
        updateHealthMonitor();
    }
}

// Dashboard functions
function updateDashboard() {
    updatePlatformStatistics();
    updateHealthAlerts();
}

function updatePlatformStatistics() {
    // In a real implementation, this would fetch data from the blockchain
    const stats = {
        totalAnimals: appState.registeredAnimals.length,
        totalPolicies: appState.activePolicies.length,
        totalClaims: appState.claims.length,
        activeOutbreaks: appState.outbreaks.filter(o => o.active).length
    };
    
    Object.entries(stats).forEach(([key, value]) => {
        updateStatistic(key, value);
    });
}

function updateStatistic(elementId, value) {
    const element = document.getElementById(elementId);
    if (element) {
        element.textContent = value;
    }
}

function updateHealthAlerts() {
    const alertsContainer = document.getElementById('healthAlerts');
    const alerts = appState.registeredAnimals.filter(animal => 
        animal.healthScore < 60 || animal.trend === 'declining'
    );
    
    if (alerts.length === 0) {
        alertsContainer.innerHTML = '<p>No recent health alerts</p>';
        return;
    }
    
    const alertsHtml = alerts.map(animal => `
        <div class="alert warning">
            <strong>${animal.id}:</strong> 
            Health score: ${animal.healthScore} (${animal.trend})
        </div>
    `).join('');
    
    alertsContainer.innerHTML = alertsHtml;
}

// Form handling
function setupFormHandlers() {
    // Register Animal Form
    document.getElementById('registerAnimalForm').addEventListener('submit', handleRegisterAnimal);
    
    // Create Policy Form
    document.getElementById('createPolicyForm').addEventListener('submit', handleCreatePolicy);
    
    // Pay Premium Form
    document.getElementById('payPremiumForm').addEventListener('submit', handlePayPremium);
    
    // Report Outbreak Form
    document.getElementById('reportOutbreakForm').addEventListener('submit', handleReportOutbreak);
    
    // Report Mortality Form
    document.getElementById('reportMortalityForm').addEventListener('submit', handleReportMortality);
    
    // Policy selection change
    document.getElementById('mortalityPolicyId').addEventListener('change', function() {
        const policyId = this.value;
        if (policyId) {
            const policy = appState.activePolicies.find(p => p.id == policyId);
            if (policy) {
                document.getElementById('mortalityAnimalId').value = policy.animalId;
            }
        }
    });
}

// Animal Registration
function handleRegisterAnimal(event) {
    event.preventDefault();
    
    const formData = {
        animalId: document.getElementById('animalId').value,
        deviceId: document.getElementById('deviceId').value,
        species: document.getElementById('species').value,
        age: parseInt(document.getElementById('ageMonths').value),
        weight: parseInt(document.getElementById('weightKg').value),
        deviceType: document.getElementById('deviceType').value,
        manufacturer: document.getElementById('manufacturer').value,
        firmwareVersion: document.getElementById('firmwareVersion').value
    };
    
    showLoading('registerLoading');
    
// Simulate blockchain transaction
    setTimeout(() => {
        // Add animal to state
        const newAnimal = {
            id: formData.animalId,
            deviceId: formData.deviceId,
            species: formData.species,
            age: formData.age,
            weight: formData.weight,
            status: 'active',
            healthScore: 85,
            trend: 'stable',
            registrationDate: new Date().toISOString()
        };
        
        appState.registeredAnimals.push(newAnimal);
        
        hideLoading('registerLoading');
        showSuccessMessage('Animal and device registered successfully!');
        document.getElementById('registerAnimalForm').reset();
        
        updateAnimalSelectors();
        updateDashboard();
    }, 2000);
}

// Health Data Update
function updateHealthData() {
    const animalId = document.getElementById('monitorAnimalId').value;
    if (!animalId) {
        alert('Please select an animal first');
        return;
    }
    
    const healthData = {
        heartRate: parseInt(document.getElementById('heartRate').value),
        bodyTemp: parseInt(document.getElementById('bodyTemp').value),
        activityLevel: parseInt(document.getElementById('activityLevel').value),
        timestamp: Date.now()
    };
    
    // Calculate health score
    const healthScore = calculateHealthScore(healthData);
    
    // Update animal health data
    const animal = appState.registeredAnimals.find(a => a.id === animalId);
    if (animal) {
        const prevScore = animal.healthScore || 85;
        animal.healthScore = healthScore;
        animal.trend = healthScore > prevScore ? 'improving' : 
                      healthScore < prevScore ? 'declining' : 'stable';
        animal.lastHealthUpdate = new Date().toISOString();
    }
    
    // Store health data
    if (!appState.healthData[animalId]) {
        appState.healthData[animalId] = [];
    }
    appState.healthData[animalId].push({...healthData, healthScore});
    
    updateHealthStatus(animalId);
    updateDashboard();
    
    showSuccessMessage('Health data updated successfully!');
}
