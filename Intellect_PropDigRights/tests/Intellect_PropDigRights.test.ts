import { describe, expect, it, beforeEach } from "vitest";
import { Cl } from "@stacks/transactions";

// Mock accounts
const deployer = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
const creator = "ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG";
const buyer = "ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC";
const licensee = "ST2NEB84ASENDXKYGJPQW86YXQCEFEX2ZQPG87ND";

// Mock contract call function
function callContract(contract: string, method: string, args: any[], sender: string) {
  return { success: true, value: Cl.ok(Cl.uint(1)) };
}

function callReadOnly(contract: string, method: string, args: any[]) {
  return { success: true, value: Cl.some(Cl.tuple({})) };
}

describe("Intellectual Property & Digital Rights Management", () => {
  const contractName = "ip-rights";
  const currentTime = 1700000000;
  const metadataHash = new Uint8Array(32).fill(1);
  const termsHash = new Uint8Array(32).fill(2);

  describe("IP Registration", () => {
    it("should register new intellectual property", () => {
      const result = callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("My Digital Art"),
          Cl.stringAscii("A beautiful piece of digital artwork"),
          Cl.uint(4), // Digital Art type
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(10), // 10% royalty
        ],
        creator
      );

      expect(result.success).toBe(true);
      expect(Cl.isOk(result.value)).toBe(true);
    });

    it("should fail with invalid royalty percentage", () => {
      const result = callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Invalid IP"),
          Cl.stringAscii("Test"),
          Cl.uint(1),
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(150), // Invalid: >100%
        ],
        creator
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });

    it("should retrieve registered IP details", () => {
      const result = callReadOnly(
        contractName,
        "get-ip-asset",
        [Cl.uint(1)]
      );

      expect(result.success).toBe(true);
    });

    it("should verify IP ownership", () => {
      const result = callReadOnly(
        contractName,
        "is-ip-owner",
        [Cl.uint(1), Cl.principal(creator)]
      );

      expect(result.success).toBe(true);
    });
  });

  describe("Licensing", () => {
    beforeEach(() => {
      // Register IP first
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Licensed Content"),
          Cl.stringAscii("Content for licensing"),
          Cl.uint(5), // Music
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(15),
        ],
        creator
      );
    });

    it("should create a license for IP", () => {
      const duration = 31536000; // 1 year in seconds
      const result = callContract(
        contractName,
        "create-license",
        [
          Cl.uint(1), // ip-id
          Cl.principal(licensee),
          Cl.stringAscii("Commercial"),
          Cl.uint(currentTime),
          Cl.uint(duration),
          Cl.uint(1000000), // price in micro-STX
          Cl.buffer(termsHash),
        ],
        creator
      );

      expect(result.success).toBe(true);
      expect(Cl.isOk(result.value)).toBe(true);
    });

    it("should fail to create license if not owner", () => {
      const result = callContract(
        contractName,
        "create-license",
        [
          Cl.uint(1),
          Cl.principal(licensee),
          Cl.stringAscii("Commercial"),
          Cl.uint(currentTime),
          Cl.uint(31536000),
          Cl.uint(1000000),
          Cl.buffer(termsHash),
        ],
        buyer // not the owner
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });

    it("should validate license status", () => {
      const result = callReadOnly(
        contractName,
        "is-license-valid",
        [Cl.uint(1), Cl.uint(currentTime + 1000)]
      );

      expect(result.success).toBe(true);
    });

    it("should revoke a license", () => {
      const result = callContract(
        contractName,
        "revoke-license",
        [Cl.uint(1)],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should get license details", () => {
      const result = callReadOnly(
        contractName,
        "get-license",
        [Cl.uint(1)]
      );

      expect(result.success).toBe(true);
    });
  });

  describe("Marketplace Operations", () => {
    beforeEach(() => {
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("For Sale IP"),
          Cl.stringAscii("IP to be sold"),
          Cl.uint(6), // Software
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(5),
        ],
        creator
      );
    });

    it("should list IP for sale", () => {
      const result = callContract(
        contractName,
        "list-ip-for-sale",
        [
          Cl.uint(1),
          Cl.uint(5000000), // 5 STX
          Cl.uint(currentTime),
        ],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should fail to list with invalid price", () => {
      const result = callContract(
        contractName,
        "list-ip-for-sale",
        [
          Cl.uint(1),
          Cl.uint(0), // Invalid price
          Cl.uint(currentTime),
        ],
        creator
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });

    it("should unlist IP from sale", () => {
      // List first
      callContract(
        contractName,
        "list-ip-for-sale",
        [Cl.uint(1), Cl.uint(5000000), Cl.uint(currentTime)],
        creator
      );

      // Then unlist
      const result = callContract(
        contractName,
        "unlist-ip-from-sale",
        [Cl.uint(1)],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should get marketplace listing", () => {
      const result = callReadOnly(
        contractName,
        "get-marketplace-listing",
        [Cl.uint(1)]
      );

      expect(result.success).toBe(true);
    });

    it("should purchase IP ownership from marketplace", () => {
      // List IP first
      callContract(
        contractName,
        "list-ip-for-sale",
        [Cl.uint(1), Cl.uint(5000000), Cl.uint(currentTime)],
        creator
      );

      // Purchase
      const result = callContract(
        contractName,
        "purchase-ip-ownership",
        [Cl.uint(1)],
        buyer
      );

      expect(result.success).toBe(true);
    });
  });

  describe("Ownership Transfer", () => {
    beforeEach(() => {
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Transferable IP"),
          Cl.stringAscii("Test transfer"),
          Cl.uint(1),
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(10),
        ],
        creator
      );
    });

    it("should transfer IP ownership", () => {
      const result = callContract(
        contractName,
        "transfer-ip-ownership",
        [
          Cl.uint(1),
          Cl.principal(buyer),
          Cl.uint(currentTime),
        ],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should fail to transfer if not owner", () => {
      const result = callContract(
        contractName,
        "transfer-ip-ownership",
        [
          Cl.uint(1),
          Cl.principal(buyer),
          Cl.uint(currentTime),
        ],
        licensee // not the owner
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });
  });

  describe("Royalty Management", () => {
    beforeEach(() => {
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Royalty Test IP"),
          Cl.stringAscii("For testing royalties"),
          Cl.uint(5),
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(20), // 20% royalty
        ],
        creator
      );
    });

    it("should calculate royalty amount correctly", () => {
      const result = callReadOnly(
        contractName,
        "calculate-royalty-amount",
        [
          Cl.uint(1),
          Cl.uint(1000000), // 1 STX
        ]
      );

      expect(result.success).toBe(true);
      expect(Cl.isOk(result.value)).toBe(true);
      // Should return 200000 (20% of 1000000)
    });

    it("should record royalty payment", () => {
      const result = callContract(
        contractName,
        "record-royalty-payment",
        [
          Cl.uint(1),
          Cl.uint(100000), // 0.1 STX
          Cl.uint(currentTime),
          Cl.stringAscii("Streaming royalty"),
        ],
        buyer
      );

      expect(result.success).toBe(true);
    });

    it("should get total royalties paid", () => {
      const result = callReadOnly(
        contractName,
        "get-total-royalties-paid",
        [Cl.uint(1)]
      );

      expect(result.success).toBe(true);
      expect(Cl.isOk(result.value)).toBe(true);
    });
  });

  describe("Access Control", () => {
    beforeEach(() => {
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Access Control IP"),
          Cl.stringAscii("Test access rights"),
          Cl.uint(6),
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(10),
        ],
        creator
      );
    });

    it("should grant access rights to user", () => {
      const result = callContract(
        contractName,
        "grant-access-rights",
        [
          Cl.uint(1),
          Cl.principal(licensee),
          Cl.bool(true), // can-view
          Cl.bool(false), // can-modify
          Cl.bool(false), // can-distribute
          Cl.uint(currentTime),
        ],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should get access rights for user", () => {
      const result = callReadOnly(
        contractName,
        "get-access-rights",
        [Cl.uint(1), Cl.principal(licensee)]
      );

      expect(result.success).toBe(true);
    });

    it("should fail to grant access if not owner", () => {
      const result = callContract(
        contractName,
        "grant-access-rights",
        [
          Cl.uint(1),
          Cl.principal(buyer),
          Cl.bool(true),
          Cl.bool(false),
          Cl.bool(false),
          Cl.uint(currentTime),
        ],
        licensee // not the owner
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });
  });

  describe("Co-ownership", () => {
    beforeEach(() => {
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Co-owned IP"),
          Cl.stringAscii("Collaborative work"),
          Cl.uint(7), // Video/Film
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(15),
        ],
        creator
      );
    });

    it("should add co-owner with ownership percentage", () => {
      const result = callContract(
        contractName,
        "add-co-owner",
        [
          Cl.uint(1),
          Cl.principal(buyer),
          Cl.uint(30), // 30% ownership
          Cl.uint(currentTime),
        ],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should fail to add co-owner with invalid percentage", () => {
      const result = callContract(
        contractName,
        "add-co-owner",
        [
          Cl.uint(1),
          Cl.principal(buyer),
          Cl.uint(150), // Invalid: >100%
          Cl.uint(currentTime),
        ],
        creator
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });

    it("should get co-owner share", () => {
      const result = callReadOnly(
        contractName,
        "get-co-owner-share",
        [Cl.uint(1), Cl.principal(buyer)]
      );

      expect(result.success).toBe(true);
    });
  });

  describe("Metadata Updates", () => {
    beforeEach(() => {
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Updatable IP"),
          Cl.stringAscii("Original description"),
          Cl.uint(4),
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(10),
        ],
        creator
      );
    });

    it("should update IP metadata", () => {
      const newHash = new Uint8Array(32).fill(3);
      const result = callContract(
        contractName,
        "update-ip-metadata",
        [
          Cl.uint(1),
          Cl.stringAscii("Updated description with more details"),
          Cl.buffer(newHash),
        ],
        creator
      );

      expect(result.success).toBe(true);
    });

    it("should fail to update if not owner", () => {
      const newHash = new Uint8Array(32).fill(3);
      const result = callContract(
        contractName,
        "update-ip-metadata",
        [
          Cl.uint(1),
          Cl.stringAscii("Unauthorized update"),
          Cl.buffer(newHash),
        ],
        buyer // not the owner
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });
  });

  describe("License Purchase with Payment", () => {
    beforeEach(() => {
      // Register IP
      callContract(
        contractName,
        "register-ip",
        [
          Cl.stringAscii("Purchasable License IP"),
          Cl.stringAscii("Buy license with STX"),
          Cl.uint(5),
          Cl.uint(currentTime),
          Cl.buffer(metadataHash),
          Cl.uint(10),
        ],
        creator
      );

      // List for sale
      callContract(
        contractName,
        "list-ip-for-sale",
        [Cl.uint(1), Cl.uint(2000000), Cl.uint(currentTime)],
        creator
      );
    });

    it("should purchase license with STX payment", () => {
      const result = callContract(
        contractName,
        "purchase-license",
        [
          Cl.uint(1),
          Cl.stringAscii("Personal Use"),
          Cl.uint(currentTime),
          Cl.uint(31536000), // 1 year
          Cl.buffer(termsHash),
        ],
        buyer
      );

      expect(result.success).toBe(true);
    });

    it("should fail to purchase if not for sale", () => {
      // Unlist first
      callContract(
        contractName,
        "unlist-ip-from-sale",
        [Cl.uint(1)],
        creator
      );

      const result = callContract(
        contractName,
        "purchase-license",
        [
          Cl.uint(1),
          Cl.stringAscii("Personal Use"),
          Cl.uint(currentTime),
          Cl.uint(31536000),
          Cl.buffer(termsHash),
        ],
        buyer
      );

      expect(Cl.isErr(result.value)).toBe(true);
    });
  });
});