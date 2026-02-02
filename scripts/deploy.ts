import { ethers, upgrades } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);

  const balance = await ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", ethers.formatEther(balance), "BNB");

  // Deploy Identity Registry
  console.log("\n--- Deploying Identity Registry ---");
  const IdentityRegistry = await ethers.getContractFactory("IdentityRegistryUpgradeable");
  const identityRegistry = await upgrades.deployProxy(
    IdentityRegistry,
    ["BRC8004 Identity", "BRC8004"],
    { initializer: "initialize", kind: "uups" }
  );
  await identityRegistry.waitForDeployment();
  const identityAddress = await identityRegistry.getAddress();
  console.log("IdentityRegistry deployed to:", identityAddress);

  // Deploy Reputation Registry
  console.log("\n--- Deploying Reputation Registry ---");
  const ReputationRegistry = await ethers.getContractFactory("ReputationRegistryUpgradeable");
  const reputationRegistry = await upgrades.deployProxy(
    ReputationRegistry,
    [identityAddress],
    { initializer: "initialize", kind: "uups" }
  );
  await reputationRegistry.waitForDeployment();
  const reputationAddress = await reputationRegistry.getAddress();
  console.log("ReputationRegistry deployed to:", reputationAddress);

  // Summary
  console.log("\n========================================");
  console.log("Deployment Summary");
  console.log("========================================");
  console.log("Network: BNB Chain");
  console.log("Chain ID: 56");
  console.log("----------------------------------------");
  console.log("IdentityRegistry:", identityAddress);
  console.log("ReputationRegistry:", reputationAddress);
  console.log("----------------------------------------");
  console.log("Agent Registry Format:");
  console.log(`eip155:56:${identityAddress}`);
  console.log("========================================");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
