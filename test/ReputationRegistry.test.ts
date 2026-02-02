import { expect } from "chai";
import { ethers, upgrades } from "hardhat";
import {
  IdentityRegistryUpgradeable,
  ReputationRegistryUpgradeable,
} from "../typechain-types";

describe("ReputationRegistryUpgradeable", function () {
  let identityRegistry: IdentityRegistryUpgradeable;
  let reputationRegistry: ReputationRegistryUpgradeable;
  let owner: any;
  let agentOwner: any;
  let reviewer: any;

  beforeEach(async function () {
    [owner, agentOwner, reviewer] = await ethers.getSigners();

    // Deploy Identity Registry
    const IdentityRegistry = await ethers.getContractFactory(
      "IdentityRegistryUpgradeable"
    );
    identityRegistry = (await upgrades.deployProxy(
      IdentityRegistry,
      ["BRC8004 Identity", "BRC8004"],
      { initializer: "initialize", kind: "uups" }
    )) as unknown as IdentityRegistryUpgradeable;

    // Deploy Reputation Registry
    const ReputationRegistry = await ethers.getContractFactory(
      "ReputationRegistryUpgradeable"
    );
    reputationRegistry = (await upgrades.deployProxy(
      ReputationRegistry,
      [await identityRegistry.getAddress()],
      { initializer: "initialize", kind: "uups" }
    )) as unknown as ReputationRegistryUpgradeable;

    // Register an agent
    await identityRegistry.connect(agentOwner).register("ipfs://QmAgent1");
  });

  describe("Give Feedback", function () {
    it("Should give feedback to an agent", async function () {
      await expect(
        reputationRegistry
          .connect(reviewer)
          .giveFeedback(
            1,
            85,
            1,
            "starred",
            "",
            "https://agent.example.com/api",
            "",
            ethers.ZeroHash
          )
      )
        .to.emit(reputationRegistry, "FeedbackGiven")
        .withArgs(1, reviewer.address, 0, 85, "starred");

      expect(
        await reputationRegistry.getFeedbackCount(1, reviewer.address)
      ).to.equal(1);
    });

    it("Should prevent self-feedback", async function () {
      await expect(
        reputationRegistry
          .connect(agentOwner)
          .giveFeedback(1, 100, 1, "starred", "", "", "", ethers.ZeroHash)
      ).to.be.revertedWithCustomError(
        reputationRegistry,
        "SelfFeedbackNotAllowed"
      );
    });

    it("Should track feedback clients", async function () {
      await reputationRegistry
        .connect(reviewer)
        .giveFeedback(1, 80, 1, "starred", "", "", "", ethers.ZeroHash);

      const clients = await reputationRegistry.getFeedbackClients(1);
      expect(clients).to.include(reviewer.address);
    });
  });

  describe("Read Feedback", function () {
    beforeEach(async function () {
      await reputationRegistry
        .connect(reviewer)
        .giveFeedback(
          1,
          85,
          1,
          "starred",
          "quality",
          "https://api.example.com",
          "ipfs://QmFeedback",
          ethers.ZeroHash
        );
    });

    it("Should read feedback correctly", async function () {
      const feedback = await reputationRegistry.readFeedback(
        1,
        reviewer.address,
        0
      );

      expect(feedback.value).to.equal(85);
      expect(feedback.valueDecimals).to.equal(1);
      expect(feedback.tag1).to.equal("starred");
      expect(feedback.tag2).to.equal("quality");
      expect(feedback.endpoint).to.equal("https://api.example.com");
      expect(feedback.revoked).to.equal(false);
    });
  });

  describe("Revoke Feedback", function () {
    beforeEach(async function () {
      await reputationRegistry
        .connect(reviewer)
        .giveFeedback(1, 85, 1, "starred", "", "", "", ethers.ZeroHash);
    });

    it("Should revoke feedback", async function () {
      await expect(reputationRegistry.connect(reviewer).revokeFeedback(1, 0))
        .to.emit(reputationRegistry, "FeedbackRevoked")
        .withArgs(1, reviewer.address, 0);

      const feedback = await reputationRegistry.readFeedback(
        1,
        reviewer.address,
        0
      );
      expect(feedback.revoked).to.equal(true);
    });

    it("Should prevent double revocation", async function () {
      await reputationRegistry.connect(reviewer).revokeFeedback(1, 0);

      await expect(
        reputationRegistry.connect(reviewer).revokeFeedback(1, 0)
      ).to.be.revertedWithCustomError(
        reputationRegistry,
        "FeedbackAlreadyRevoked"
      );
    });
  });

  describe("Summary", function () {
    beforeEach(async function () {
      // Give multiple feedbacks
      await reputationRegistry
        .connect(reviewer)
        .giveFeedback(1, 80, 1, "starred", "", "", "", ethers.ZeroHash);
      await reputationRegistry
        .connect(reviewer)
        .giveFeedback(1, 90, 1, "starred", "", "", "", ethers.ZeroHash);
    });

    it("Should calculate summary correctly", async function () {
      const summary = await reputationRegistry.getSummary(
        1,
        [reviewer.address],
        "",
        ""
      );

      expect(summary.count).to.equal(2);
      expect(summary.summaryValue).to.equal(170); // 80 + 90
      expect(summary.summaryValueDecimals).to.equal(1);
    });

    it("Should filter by tag", async function () {
      await reputationRegistry
        .connect(reviewer)
        .giveFeedback(1, 50, 1, "uptime", "", "", "", ethers.ZeroHash);

      const summary = await reputationRegistry.getSummary(
        1,
        [reviewer.address],
        "starred",
        ""
      );

      expect(summary.count).to.equal(2); // Only "starred" feedbacks
    });
  });
});
