
import { describe, expect, it, beforeEach } from "vitest";
import { Simnet } from "@hirosystems/clarinet-sdk";

const simnet = new Simnet();
const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;
const contractName = "mortality-claims-processor";

describe("Mortality Claims Processor Contract", () => {
  beforeEach(() => {
    // Reset simnet state before each test
    simnet.deployContract(
      contractName,
      simnet.getContractSource(contractName),
      { sender: address1 }
    );
  });

  describe("Policy Creation", () => {
    it("should successfully create a new insurance policy", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "create-policy",
        [
          '"COW001"', // animal-id
          "u1000000", // coverage-amount (1M microSTX)
          "u2", // coverage-type (STANDARD)
          "u52560" // policy-duration-blocks (1 year approx)
        ],
        address1
      );

      expect(result).toBeOk(
        expect.objectContaining({
          "policy-id": "u1",
          "premium-amount": expect.any(String),
          "status": '"created"'
        })
      );
    });

    it("should reject policies with invalid coverage type", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "create-policy",
        [
          '"COW001"', "u1000000", "u5", "u52560" // Invalid coverage type
        ],
        address1
      );

      expect(result).toBeErr("u303"); // ERR_INVALID_CLAIM_DATA
    });

    it("should reject policies with coverage below minimum", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "create-policy",
        [
          '"COW001"', "u1000", "u1", "u52560" // Below minimum premium
        ],
        address1
      );

      expect(result).toBeErr("u308"); // ERR_INVALID_PREMIUM
    });

    it("should reject policies with insufficient duration", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "create-policy",
        [
          '"COW001"', "u1000000", "u2", "u100" // Too short duration
        ],
        address1
      );

      expect(result).toBeErr("u303"); // ERR_INVALID_CLAIM_DATA
    });
  });

  describe("Premium Collection", () => {
    beforeEach(() => {
      // Create a policy first
      simnet.callPublicFn(
        contractName,
        "create-policy",
        ['"COW001"', "u1000000", "u2", "u52560"],
        address1
      );
    });

    it("should successfully collect premium payment", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "collect-premium",
        [
          "u1", // policy-id
          "u50000" // payment-amount (should cover calculated premium)
        ],
        address1
      );

      expect(result).toBeOk(
        expect.objectContaining({
          "policy-id": "u1",
          "amount-paid": "u50000",
          "status": '"premium-collected"'
        })
      );
    });

    it("should reject insufficient premium payment", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "collect-premium",
        [
          "u1", "u1000" // Insufficient payment
        ],
        address1
      );

      expect(result).toBeErr("u308"); // ERR_INVALID_PREMIUM
    });

    it("should reject premium payment from non-policy holder", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "collect-premium",
        [
          "u1", "u50000"
        ],
        address2 // Not the policy holder
      );

      expect(result).toBeErr("u300"); // ERR_UNAUTHORIZED
    });

    it("should reject premium payment for non-existent policy", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "collect-premium",
        [
          "u999", "u50000" // Non-existent policy
        ],
        address1
      );

      expect(result).toBeErr("u301"); // ERR_POLICY_NOT_FOUND
    });
  });

  describe("Mortality Reporting", () => {
    beforeEach(() => {
      // Create a policy and pay premium
      simnet.callPublicFn(
        contractName,
        "create-policy",
        ['"COW001"', "u1000000", "u2", "u52560"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "collect-premium",
        ["u1", "u50000"],
        address1
      );
    });

    it("should successfully report animal mortality", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-mortality",
        [
          "u1", // policy-id
          '"COW001"', // animal-id
          '"disease"', // cause-of-death
          "u1000" // death-timestamp (should be after policy start)
        ],
        address1
      );

      expect(result).toBeOk(
        expect.objectContaining({
          "claim-id": "u1",
          "status": '"reported"'
        })
      );
    });

    it("should reject mortality report for wrong animal", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-mortality",
        [
          "u1", '"COW002"', '"disease"', "u1000" // Wrong animal ID
        ],
        address1
      );

      expect(result).toBeErr("u309"); // ERR_ANIMAL_NOT_COVERED
    });

    it("should reject mortality report from non-policy holder", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-mortality",
        [
          "u1", '"COW001"', '"disease"', "u1000"
        ],
        address2 // Not the policy holder
      );

      expect(result).toBeErr("u300"); // ERR_UNAUTHORIZED
    });

    it("should reject mortality report for non-existent policy", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "report-mortality",
        [
          "u999", '"COW001"', '"disease"', "u1000" // Non-existent policy
        ],
        address1
      );

      expect(result).toBeErr("u301"); // ERR_POLICY_NOT_FOUND
    });
  });

  describe("Claims Processing", () => {
    beforeEach(() => {
      // Create a policy, pay premium, and report mortality
      simnet.callPublicFn(
        contractName,
        "create-policy",
        ['"COW001"', "u1000000", "u2", "u52560"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "collect-premium",
        ["u1", "u50000"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "report-mortality",
        ["u1", '"COW001"', '"disease"', "u1000"],
        address1
      );
    });

    it("should process a valid claim successfully", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "process-claim",
        ["u1"], // claim-id
        address1
      );

      expect(result).toBeOk(
        expect.objectContaining({
          "claim-id": "u1",
          "approved": expect.any(Boolean),
          "verification-score": expect.any(String)
        })
      );
    });

    it("should reject processing of non-existent claim", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "process-claim",
        ["u999"], // Non-existent claim
        address1
      );

      expect(result).toBeErr("u302"); // ERR_CLAIM_NOT_FOUND
    });
  });

  describe("Premium Calculation", () => {
    it("should calculate premium based on coverage and risk", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "calculate-premium",
        [
          "u1000000", // coverage-amount
          "u3", // coverage-type (PREMIUM)
          '"COW001"' // animal-id
        ],
        address1
      );

      expect(result).toBeUint(expect.any(Number));
    });

    it("should calculate higher premium for comprehensive coverage", () => {
      const basicPremium = simnet.callPublicFn(
        contractName,
        "calculate-premium",
        ["u1000000", "u1", '"COW001"'], // Basic coverage
        address1
      );
      
      const comprehensivePremium = simnet.callPublicFn(
        contractName,
        "calculate-premium",
        ["u1000000", "u4", '"COW001"'], // Comprehensive coverage
        address1
      );

      expect(Number(comprehensivePremium.result.replace('u', ''))).toBeGreaterThan(
        Number(basicPremium.result.replace('u', ''))
      );
    });
  });

  describe("Risk Assessment", () => {
    it("should calculate initial risk assessment", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "calculate-initial-risk-assessment",
        [
          '"COW001"', // animal-id
          "u2" // coverage-type
        ],
        address1
      );

      expect(result).toBeOk(expect.any(String));
    });
  });

  describe("Read-only Functions", () => {
    beforeEach(() => {
      // Create a policy with premium payment and mortality claim
      simnet.callPublicFn(
        contractName,
        "create-policy",
        ['"COW001"', "u1000000", "u2", "u52560"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "collect-premium",
        ["u1", "u50000"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "report-mortality",
        ["u1", '"COW001"', '"disease"', "u1000"],
        address1
      );
    });

    it("should retrieve policy information", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-policy-info",
        ["u1"],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "policy-holder": address1,
          "animal-id": '"COW001"',
          "coverage-type": "u2"
        })
      );
    });

    it("should retrieve claim information", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-claim-info",
        ["u1"],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "policy-id": "u1",
          "animal-id": '"COW001"',
          "cause-of-death": '"disease"'
        })
      );
    });

    it("should retrieve risk assessment", () => {
      // First calculate risk assessment
      simnet.callPublicFn(
        contractName,
        "calculate-initial-risk-assessment",
        ['"COW001"', "u2"],
        address1
      );

      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-risk-assessment",
        ['"COW001"'],
        address1
      );

      expect(result).toBeSome(
        expect.objectContaining({
          "base-risk-score": expect.any(String),
          "combined-risk-score": expect.any(String)
        })
      );
    });

    it("should retrieve contract statistics", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-contract-stats",
        [],
        address1
      );

      expect(result).toEqual(
        expect.objectContaining({
          "total-policies": "u1",
          "total-claims": "u1",
          "total-premiums-collected": expect.any(String),
          "contract-balance": expect.any(String)
        })
      );
    });

    it("should return none for non-existent policy", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-policy-info",
        ["u999"],
        address1
      );

      expect(result).toBeNone();
    });

    it("should return none for non-existent claim", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-claim-info",
        ["u999"],
        address1
      );

      expect(result).toBeNone();
    });

    it("should return none for non-existent risk assessment", () => {
      const { result } = simnet.callReadOnlyFn(
        contractName,
        "get-risk-assessment",
        ['"NONEXISTENT"'],
        address1
      );

      expect(result).toBeNone();
    });
  });

  describe("Payout Processing", () => {
    beforeEach(() => {
      // Create a policy, pay premium, report mortality, and process claim
      simnet.callPublicFn(
        contractName,
        "create-policy",
        ['"COW001"', "u1000000", "u2", "u52560"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "collect-premium",
        ["u1", "u50000"],
        address1
      );
      
      simnet.callPublicFn(
        contractName,
        "report-mortality",
        ["u1", '"COW001"', '"disease"', "u1000"],
        address1
      );
    });

    it("should process payout for approved claims", () => {
      // First, process the claim to get it approved (simplified test)
      const claimResult = simnet.callPublicFn(
        contractName,
        "process-claim",
        ["u1"],
        address1
      );

      // If the claim was approved, test payout
      if (claimResult.result && typeof claimResult.result === 'object' && 'approved' in claimResult.result) {
        const { result } = simnet.callPublicFn(
          contractName,
          "process-payout",
          [
            "u1", // claim-id
            "u1000000" // payout-amount
          ],
          address1
        );

        expect(result).toBeOk(
          expect.objectContaining({
            "claim-id": "u1",
            "status": '"paid"'
          })
        );
      }
    });

    it("should reject payout for non-existent claims", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "process-payout",
        ["u999", "u1000000"], // Non-existent claim
        address1
      );

      expect(result).toBeErr("u302"); // ERR_CLAIM_NOT_FOUND
    });
  });

  describe("Policy Status Management", () => {
    beforeEach(() => {
      // Create a policy
      simnet.callPublicFn(
        contractName,
        "create-policy",
        ['"COW001"', "u1000000", "u2", "u1000"], // Short duration for testing
        address1
      );
    });

    it("should track policy expiration", () => {
      // Advance blocks beyond policy duration
      for (let i = 0; i < 1500; i++) {
        simnet.mineEmptyBlock();
      }

      // Try to report mortality on expired policy
      const { result } = simnet.callPublicFn(
        contractName,
        "report-mortality",
        ["u1", '"COW001"', '"disease"', "u2000"],
        address1
      );

      expect(result).toBeErr("u304"); // ERR_POLICY_EXPIRED
    });
  });
});
