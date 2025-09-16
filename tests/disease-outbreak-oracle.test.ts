
import { describe, expect, it, beforeEach } from "vitest";
import { Simnet } from "@hirosystems/clarinet-sdk";

const simnet = new Simnet();
const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;
const contractName = "disease-outbreak-oracle";

describe("Disease Outbreak Oracle Contract", () => {
  beforeEach(() => {
    // Reset simnet state before each test
    simnet.deployContract(
      contractName,
      simnet.getContractSource(contractName),
      { sender: address1 }
    );
  });

  describe("Data Source Management", () => {
    it("should successfully register a new data source", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', // source-id
          '"State Veterinary Department"', // source-name
          '"government"', // source-type
          "u5", // authority-level (highest)
          '"contact@vetdept.gov"' // contact-info
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "source-id": '"VET_DEPT_001"',
          "status": '"registered"'
        }
      );
    });

    it("should prevent duplicate data source registration", () => {
      // First registration should succeed
      simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', '"State Veterinary Department"',
          '"government"', "u5", '"contact@vetdept.gov"'
        ],
        address1
      );

      // Second registration should fail
      const { result } = simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', '"Another Department"',
          '"government"', "u4", '"other@contact.gov"'
        ],
        address1
      );

      expect(result).toBeErr("u204"); // ERR_DATA_SOURCE_EXISTS
    });

    it("should reject invalid authority levels", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"INVALID_SOURCE"', '"Test Source"',
          '"private"', "u10", '"contact@test.com"' // Invalid authority level
        ],
        address1
      );

      expect(result).toBeErr("u203"); // ERR_INVALID_DATA_SOURCE
    });

    it("should only allow contract owner to register data sources", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"UNAUTHORIZED"', '"Test Source"',
          '"private"', "u3", '"contact@test.com"'
        ],
        address2 // Not the owner
      );

      expect(result).toBeErr("u200"); // ERR_UNAUTHORIZED
    });
  });

  describe("Disease Outbreak Reporting", () => {
    beforeEach(() => {
      // Register a data source first
      simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', '"State Veterinary Department"',
          '"government"', "u5", '"contact@vetdept.gov"'
        ],
        address1
      );
    });

    it("should successfully report a disease outbreak", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Foot and Mouth Disease"', // disease-name
          '"Region A"', // location-region
          "u100", // location-x
          "u200", // location-y
          "u3", // severity-level (HIGH)
          '"cattle,sheep"', // affected-species
          "u15", // confirmed-cases
          "u8", // suspected-cases
          '"VET_DEPT_001"' // source-id
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "outbreak-id": "u1",
          "status": '"reported"'
        }
      );
    });

    it("should reject reports from inactive data sources", () => {
      // First deactivate the data source (simplified - in real scenario there would be a deactivate function)
      // For this test, we'll try to use a non-existent source
      const { result } = simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Test Disease"', '"Region B"', "u50", "u100",
          "u2", '"cattle"', "u5", "u3", '"NONEXISTENT_SOURCE"'
        ],
        address1
      );

      expect(result).toBeErr("u203"); // ERR_INVALID_DATA_SOURCE
    });

    it("should reject invalid severity levels", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Test Disease"', '"Region B"', "u50", "u100",
          "u5", '"cattle"', "u5", "u3", '"VET_DEPT_001"' // Invalid severity level (u5)
        ],
        address1
      );

      expect(result).toBeErr("u206"); // ERR_INVALID_SEVERITY
    });

    it("should reject invalid location coordinates", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Test Disease"', '"Region B"', "u0", "u0", // Invalid coordinates
          "u2", '"cattle"', "u5", "u3", '"VET_DEPT_001"'
        ],
        address1
      );

      expect(result).toBeErr("u205"); // ERR_INVALID_LOCATION
    });
  });

  describe("Outbreak Status Updates", () => {
    beforeEach(() => {
      // Register a data source and create an outbreak
      simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', '"State Veterinary Department"',
          '"government"', "u5", '"contact@vetdept.gov"'
        ],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Foot and Mouth Disease"', '"Region A"', "u100", "u200",
          "u2", '"cattle"', "u5", "u3", '"VET_DEPT_001"'
        ],
        address1
      );
    });

    it("should successfully update outbreak status", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "update-outbreak-status",
        [
          "u1", // outbreak-id
          "u20", // new-confirmed-cases
          "u15", // new-suspected-cases
          "u4", // new-severity (CRITICAL)
          '"contained"', // containment-status
          '"VET_DEPT_001"' // source-id
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "outbreak-id": "u1",
          "status": '"updated"'
        }
      );
    });

    it("should reject updates for non-existent outbreaks", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "update-outbreak-status",
        [
          "u999", "u20", "u15", "u3", '"contained"', '"VET_DEPT_001"'
        ],
        address1
      );

      expect(result).toBeErr("u202"); // ERR_OUTBREAK_NOT_FOUND
    });

    it("should update active outbreak counter when resolved", () => {
      // Update outbreak to resolved status
      simnet.callPublicFn(
        contractName,
        "update-outbreak-status",
        [
          "u1", "u20", "u15", "u1", '"resolved"', '"VET_DEPT_001"'
        ],
        address1
      );

      // Check oracle stats
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-oracle-stats",
        [],
        address1
      );

      expect(result).toEqual(
        expect.objectContaining({
          "active-outbreaks": "u0" // Should be decremented
        })
      );
    });
  });

  describe("Disease Database Management", () => {
    it("should successfully add disease information", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "add-disease-info",
        [
          '"FMD_001"', // disease-id
          '"Foot and Mouth Disease"', // disease-name
          '"viral"', // disease-category
          '"cattle,sheep,goats,pigs"', // affected-species
          '"Fever, blisters, lameness"', // symptoms
          '"airborne,contact"', // transmission-method
          "u7", // incubation-period (days)
          "u15", // mortality-rate (percentage)
          true, // treatment-available
          '"Vaccination, quarantine, disinfection"' // prevention-measures
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "disease-id": '"FMD_001"',
          "status": '"added"'
        }
      );
    });

    it("should only allow contract owner to add disease info", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "add-disease-info",
        [
          '"TEST_001"', '"Test Disease"', '"viral"', '"cattle"',
          '"test symptoms"', '"contact"', "u5", "u10", false, '"none"'
        ],
        address2 // Not the owner
      );

      expect(result).toBeErr("u200"); // ERR_UNAUTHORIZED
    });
  });

  describe("Read-only Functions", () => {
    beforeEach(() => {
      // Setup test data
      simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', '"State Veterinary Department"',
          '"government"', "u5", '"contact@vetdept.gov"'
        ],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Foot and Mouth Disease"', '"Region A"', "u100", "u200",
          "u3", '"cattle"', "u10", "u5", '"VET_DEPT_001"'
        ],
        address1
      );
    });

    it("should retrieve outbreak information", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-outbreak-info",
        ["u1"],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "disease-name": '"Foot and Mouth Disease"',
          "location-region": '"Region A"',
          "severity-level": "u3"
        })
      );
    });

    it("should retrieve data source information", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-data-source-info",
        ['"VET_DEPT_001"'],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "source-name": '"State Veterinary Department"',
          "authority-level": "u5",
          "is-active": true
        })
      );
    });

    it("should retrieve regional risk levels", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-risk-level",
        ['"Region A"'],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "total-outbreaks": expect.any(String)
        })
      );
    });

    it("should validate outbreak data correctly", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "validate-outbreak-data",
        ['"Test Disease"', "u2", "u5"],
        address1
      );

      expect(result).toBe(true);
    });

    it("should reject invalid outbreak data", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "validate-outbreak-data",
        ['""', "u5", "u0"], // Empty disease name and zero cases
        address1
      );

      expect(result).toBe(false);
    });

    it("should retrieve oracle statistics", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-oracle-stats",
        [],
        address1
      );

      expect(result).toEqual(
        expect.objectContaining({
          "total-outbreaks": "u1",
          "active-outbreaks": "u1",
          "total-data-sources": "u1",
          "oracle-active": true
        })
      );
    });

    it("should return none for non-existent outbreak", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-outbreak-info",
        ["u999"],
        address1
      );

      expect(result).toBeNone();
    });

    it("should return none for non-existent data source", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-data-source-info",
        ['"NONEXISTENT"'],
        address1
      );

      expect(result).toBeNone();
    });
  });

  describe("Regional Risk Assessment", () => {
    beforeEach(() => {
      // Setup test data
      simnet.callPublicFn(
        contractName,
        "register-data-source",
        [
          '"VET_DEPT_001"', '"State Veterinary Department"',
          '"government"', "u5", '"contact@vetdept.gov"'
        ],
        address1
      );
    });

    it("should update regional risk when outbreak is reported", () => {
      // Report a high-severity outbreak
      simnet.callPublicFn(
        contractName,
        "report-disease-outbreak",
        [
          '"Highly Pathogenic Avian Influenza"', '"Region B"', "u150", "u250",
          "u4", '"poultry"', "u50", "u30", '"VET_DEPT_001"'
        ],
        address1
      );

      // Check that regional risk was updated
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-risk-level",
        ['"Region B"'],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "total-outbreaks": "u1"
        })
      );
    });

    it("should manually update regional risk", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "update-regional-risk",
        [
          '"Region C"', // region
          '"African Swine Fever"', // disease-name
          "u4" // severity-level
        ],
        address1
      );

      expect(result).toBeOk(expect.any(String));
    });
  });
});
