// Smart Contract Deployment Script
const hre = require("hardhat");

async function main() {
  console.log("🚀 Starting BIE Token and Auction Contract deployment...\n");

  // Get deployer account
  const [deployer] = await hre.ethers.getSigners();
  console.log("📝 Deploying contracts with account:", deployer.address);
  console.log("💰 Account balance:", (await deployer.getBalance()).toString(), "\n");

  // 1. Deploy BIE Token
  console.log("📦 Deploying BIE Token...");
  const BIEToken = await hre.ethers.getContractFactory("BIEToken");
  const initialSupply = 1000000000; // 10亿 BIE
  const bieToken = await BIEToken.deploy(initialSupply);
  await bieToken.deployed();
  console.log("✅ BIE Token deployed to:", bieToken.address);
  console.log("   Initial supply:", initialSupply, "BIE\n");

  // 2. Deploy Auction Contract
  console.log("📦 Deploying Auction Contract...");
  const AuctionContract = await hre.ethers.getContractFactory("AuctionContract");
  const feeCollector = deployer.address; // 使用部署者地址作为费用收集器
  const auctionContract = await AuctionContract.deploy(
    bieToken.address,
    feeCollector
  );
  await auctionContract.deployed();
  console.log("✅ Auction Contract deployed to:", auctionContract.address);
  console.log("   Fee Collector:", feeCollector, "\n");

  // 3. Deploy Staking Contract
  console.log("📦 Deploying Staking Contract...");
  const StakingContract = await hre.ethers.getContractFactory("StakingContract");
  const stakingContract = await StakingContract.deploy(bieToken.address);
  await stakingContract.deployed();
  console.log("✅ Staking Contract deployed to:", stakingContract.address, "\n");

  // 4. Mint some BIE tokens for testing
  console.log("💸 Minting test tokens...");
  const testAmount = hre.ethers.utils.parseEther("10000000"); // 1000万 BIE
  await bieToken.mint(deployer.address, testAmount);
  console.log("✅ Minted", hre.ethers.utils.formatEther(testAmount), "BIE to", deployer.address, "\n");

  // 5. Summary
  console.log("=" .repeat(60));
  console.log("📋 Deployment Summary:");
  console.log("=" .repeat(60));
  console.log("BIE Token Address:        ", bieToken.address);
  console.log("Auction Contract Address: ", auctionContract.address);
  console.log("Staking Contract Address: ", stakingContract.address);
  console.log("Deployer Address:         ", deployer.address);
  console.log("Fee Collector:            ", feeCollector);
  console.log("=" .repeat(60), "\n");

  console.log("📝 Next steps:");
  console.log("1. Update .env.local with contract addresses:");
  console.log(`   NEXT_PUBLIC_BIE_TOKEN_ADDRESS=${bieToken.address}`);
  console.log(`   NEXT_PUBLIC_AUCTION_CONTRACT_ADDRESS=${auctionContract.address}`);
  console.log(`   NEXT_PUBLIC_STAKING_CONTRACT_ADDRESS=${stakingContract.address}`);
  console.log("\n2. Verify contracts on explorer");
  console.log("\n3. Start using the system!\n");
  console.log("   - Auction: http://localhost:3000/admin/auction");
  console.log("   - Staking: http://localhost:3000/staking/node\n");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
