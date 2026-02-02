import { expect } from "chai";
import { ethers, upgrades } from "hardhat";
import { IdentityRegistryUpgradeable } from "../typechain-types";

describe("IdentityRegistryUpgradeable", function () {
  let identityRegistry: IdentityRegistryUpgradeable;
  let owner: any;
  let user1: any;
  let user2: any;

  beforeEach(async function () {
    [owner, user1, user2] = await ethers.getSigners();

    const IdentityRegistry = await ethers.getContractFactory(
      "IdentityRegistryUpgradeable"
    );
    identityRegistry = (await upgrades.deployProxy(
      IdentityRegistry,
      ["BRC8004 Identity", "BRC8004"],
      { initializer: "initialize", kind: "uups" }
    )) as unknown as IdentityRegistryUpgradeable;
  });

  describe("Registration", function () {
    it("Should register a new agent", async function () {
      const agentURI = "ipfs://QmTest123";

      await expect(identityRegistry.connect(user1).register(agentURI))
        .to.emit(identityRegistry, "AgentRegistered")
        .withArgs(1, user1.address, agentURI);

      expect(await identityRegistry.totalSupply()).to.equal(1);
      expect(await identityRegistry.ownerOf(1)).to.equal(user1.address);
      expect(await identityRegistry.tokenURI(1)).to.equal(agentURI);
    });

    it("Should set agent wallet on registration", async function () {
      await identityRegistry.connect(user1).register("ipfs://QmTest");
      expect(await identityRegistry.getAgentWallet(1)).to.equal(user1.address);
    });

    it("Should revert with empty URI", async function () {
      await expect(
        identityRegistry.connect(user1).register("")
      ).to.be.revertedWithCustomError(identityRegistry, "InvalidAgentURI");
    });
  });

  describe("Agent URI", function () {
    beforeEach(async function () {
      await identityRegistry.connect(user1).register("ipfs://QmOriginal");
    });

    it("Should update agent URI by owner", async function () {
      const newURI = "ipfs://QmUpdated";
      await expect(identityRegistry.connect(user1).setAgentURI(1, newURI))
        .to.emit(identityRegistry, "AgentURIUpdated")
        .withArgs(1, newURI);

      expect(await identityRegistry.tokenURI(1)).to.equal(newURI);
    });

    it("Should revert when non-owner tries to update", async function () {
      await expect(
        identityRegistry.connect(user2).setAgentURI(1, "ipfs://QmHack")
      ).to.be.revertedWithCustomError(
        identityRegistry,
        "NotAgentOwnerOrApproved"
      );
    });
  });

  describe("Metadata", function () {
    beforeEach(async function () {
      await identityRegistry.connect(user1).register("ipfs://QmTest");
    });

    it("Should set and get metadata", async function () {
      const key = "customKey";
      const value = ethers.toUtf8Bytes("customValue");

      await identityRegistry.connect(user1).setMetadata(1, key, value);
      const result = await identityRegistry.getMetadata(1, key);

      expect(ethers.toUtf8String(result)).to.equal("customValue");
    });
  });

  describe("Transfer", function () {
    beforeEach(async function () {
      await identityRegistry.connect(user1).register("ipfs://QmTest");
    });

    it("Should clear agent wallet on transfer", async function () {
      expect(await identityRegistry.getAgentWallet(1)).to.equal(user1.address);

      await identityRegistry
        .connect(user1)
        .transferFrom(user1.address, user2.address, 1);

      expect(await identityRegistry.ownerOf(1)).to.equal(user2.address);
      expect(await identityRegistry.getAgentWallet(1)).to.equal(
        ethers.ZeroAddress
      );
    });
  });
});
