
import { describe, expect, it, beforeEach } from "vitest";
import { Simnet } from "@hirosystems/clarinet-sdk";

const simnet = new Simnet();
const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;
const contractName = "animal-health-monitor";

describe("Animal Health Monitor Contract", () => {
  beforeEach(() => {
    // Reset simnet state before each test
    simnet.deployContract(
      contractName,
      simnet.getContractSource(contractName),
      { sender: address1 }
    );
  });

  describe("Animal Registration", () => {
    it("should successfully register a new animal with IoT device", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', // animal-id
          '"DEVICE001"', // device-id
          '"cattle"', // species
          "u24", // age-months
          "u500", // weight-kg
          '"wearable-collar"', // device-type
          '"FarmTech"', // manufacturer
          '"v2.1.0"' // firmware-version
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "animal-id": '"COW001"',
          "device-id": '"DEVICE001"',
          "status": '"registered"'
        }
      );
    });

    it("should prevent duplicate animal registration", () => {
      // First registration should succeed
      simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE001"', '"cattle"',
          "u24", "u500", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );

      // Second registration should fail
      const { result } = simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE002"', '"cattle"',
          "u30", "u600", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );

      expect(result).toBeErr("u101"); // ERR_INVALID_ANIMAL
    });

    it("should prevent duplicate device registration", () => {
      // First registration should succeed
      simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE001"', '"cattle"',
          "u24", "u500", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );

      // Second registration with same device should fail
      const { result } = simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW002"', '"DEVICE001"', '"cattle"',
          "u30", "u600", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );

      expect(result).toBeErr("u104"); // ERR_DEVICE_ALREADY_REGISTERED
    });
  });

  describe("Health Data Updates", () => {
    beforeEach(() => {
      // Register an animal first
      simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE001"', '"cattle"',
          "u24", "u500", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );
    });

    it("should successfully update health data", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "update-health-data",
        [
          '"COW001"', // animal-id
          "u75", // heart-rate
          "u385", // body-temperature
          "u450", // activity-level
          "u300", // rumination-time
          "u5000", // steps-count
          "u100", // location-x
          "u200" // location-y
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "animal-id": '"COW001"',
          "timestamp": expect.any(String),
          "status": '"updated"'
        }
      );
    });

    it("should reject invalid heart rate data", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "update-health-data",
        [
          '"COW001"', "u0", "u385", "u450",
          "u300", "u5000", "u100", "u200"
        ],
        address1
      );

      expect(result).toBeErr("u103"); // ERR_INVALID_HEALTH_DATA
    });

    it("should reject invalid temperature data", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "update-health-data",
        [
          '"COW001"', "u75", "u300", "u450",
          "u300", "u5000", "u100", "u200"
        ],
        address1
      );

      expect(result).toBeErr("u103"); // ERR_INVALID_HEALTH_DATA
    });
  });

  describe("Health Score Calculation", () => {
    beforeEach(() => {
      // Register an animal first
      simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE001"', '"cattle"',
          "u24", "u500", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );
    });

    it("should calculate health score correctly", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "calculate-health-score",
        [
          '"COW001"', // animal-id
          "u75", // heart-rate (within normal range)
          "u385", // body-temperature (within normal range)
          "u450", // activity-level (above minimum)
          "u300" // rumination-time (within limits)
        ],
        address1
      );

      expect(result).toBeOk(expect.any(String));
    });

    it("should generate alerts for poor health scores", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "calculate-health-score",
        [
          '"COW001"', // animal-id
          "u40", // heart-rate (below normal)
          "u370", // body-temperature (below normal)
          "u100", // activity-level (low)
          "u600" // rumination-time (high)
        ],
        address1
      );

      expect(result).toBeOk(expect.any(String));
    });
  });

  describe("Read-only Functions", () => {
    beforeEach(() => {
      // Register an animal first
      simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE001"', '"cattle"',
          "u24", "u500", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );
    });

    it("should retrieve animal information", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-animal-info",
        ['"COW001"'],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "animal-id": '"COW001"',
          "species": '"cattle"',
          "owner": address1
        })
      );
    });

    it("should retrieve device information", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-device-info",
        ['"DEVICE001"'],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "device-id": '"DEVICE001"',
          "device-type": '"wearable-collar"',
          "manufacturer": '"FarmTech"'
        })
      );
    });

    it("should retrieve platform statistics", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-platform-stats",
        [],
        address1
      );

      expect(result).toEqual(
        expect.objectContaining({
          "total-animals": "u1",
          "total-devices": "u1",
          "monitoring-active": true
        })
      );
    });

    it("should return none for non-existent animal", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-animal-info",
        ['"NONEXISTENT"'],
        address1
      );

      expect(result).toBeNone();
    });
  });

  describe("Health Thresholds Management", () => {
    beforeEach(() => {
      // Register an animal first
      simnet.callPublicFn(
        contractName,
        "register-animal",
        [
          '"COW001"', '"DEVICE001"', '"cattle"',
          "u24", "u500", '"wearable-collar"',
          '"FarmTech"', '"v2.1.0"'
        ],
        address1
      );
    });

    it("should allow owner to set custom health thresholds", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "set-health-thresholds",
        [
          '"COW001"', // animal-id
          "u65", // min-heart-rate
          "u110", // max-heart-rate
          "u375", // min-temperature
          "u390", // max-temperature
          "u250", // min-activity
          "u500" // max-rumination
        ],
        address1
      );

      expect(result).toBeOk(
        {
          "animal-id": '"COW001"',
          "status": '"thresholds-updated"'
        }
      );
    });

    it("should reject threshold updates from non-owners", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "set-health-thresholds",
        [
          '"COW001"', "u65", "u110", "u375",
          "u390", "u250", "u500"
        ],
        address2 // Different user
      );

      expect(result).toBeErr("u100"); // ERR_UNAUTHORIZED
    });

    it("should reject invalid threshold values", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "set-health-thresholds",
        [
          '"COW001"', "u20", "u250", "u300", // Invalid heart rate and temperature
          "u450", "u250", "u500"
        ],
        address1
      );

      expect(result).toBeErr("u107"); // ERR_THRESHOLD_OUT_OF_RANGE
    });
  });
});
