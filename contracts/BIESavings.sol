// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title BIESavings
 * @dev BIE 原生代币理财存款合约
 * - 年化收益率: 8.5%
 * - 最小存款: 1000 BIE
 * - 利息每小时结算
 * - 无锁定期，随时可取
 */
contract BIESavings is ReentrancyGuard, Ownable {
    // 年化收益率 (8.5% = 850 / 10000)
    uint256 public constant APY = 850;
    uint256 public constant APY_DENOMINATOR = 10000;

    // 最小存款金额 (1000 BIE)
    uint256 public constant MIN_DEPOSIT = 1000 ether;

    // 每小时利率 = APY / 365 / 24
    // 8.5% / 365 / 24 = 0.00097% per hour
    // 计算: 850 / 10000 / 365 / 24 = 850 / 87600000
    uint256 public constant INTEREST_RATE_NUMERATOR = 850;
    uint256 public constant INTEREST_RATE_DENOMINATOR = 87600000; // 10000 * 365 * 24

    // 用户存款信息
    struct DepositInfo {
        uint256 amount;           // 存款金额
        uint256 depositedAt;      // 首次存款时间
        uint256 lastClaimAt;      // 上次领取利息时间
        uint256 totalEarned;      // 累计已领取收益
    }

    // 用户地址 => 存款信息
    mapping(address => DepositInfo) public deposits;

    // 合约总存款
    uint256 public totalDeposits;

    // 合约利息池（用于支付利息）
    uint256 public interestPool;

    // 事件
    event Deposited(address indexed user, uint256 amount, uint256 timestamp);
    event Withdrawn(address indexed user, uint256 amount, uint256 timestamp);
    event InterestClaimed(address indexed user, uint256 amount, uint256 timestamp);
    event InterestPoolFunded(address indexed funder, uint256 amount);

    constructor() Ownable(msg.sender) {}

    /**
     * @dev 存款（发送原生 BIE）
     */
    function deposit() external payable nonReentrant {
        require(msg.value >= MIN_DEPOSIT || deposits[msg.sender].amount > 0, "Minimum deposit is 1000 BIE");
        require(msg.value > 0, "Amount must be greater than 0");

        // 如果有待领取利息，先结算
        uint256 pendingInterest = calculatePendingInterest(msg.sender);
        if (pendingInterest > 0 && interestPool >= pendingInterest) {
            deposits[msg.sender].totalEarned += pendingInterest;
            interestPool -= pendingInterest;
            payable(msg.sender).transfer(pendingInterest);
            emit InterestClaimed(msg.sender, pendingInterest, block.timestamp);
        }

        // 更新存款信息
        if (deposits[msg.sender].amount == 0) {
            deposits[msg.sender].depositedAt = block.timestamp;
        }
        deposits[msg.sender].amount += msg.value;
        deposits[msg.sender].lastClaimAt = block.timestamp;

        totalDeposits += msg.value;

        emit Deposited(msg.sender, msg.value, block.timestamp);
    }

    /**
     * @dev 提取存款
     * @param amount 提取金额
     */
    function withdraw(uint256 amount) external nonReentrant {
        require(amount > 0, "Amount must be greater than 0");
        require(deposits[msg.sender].amount >= amount, "Insufficient deposit balance");

        uint256 remaining = deposits[msg.sender].amount - amount;
        require(remaining == 0 || remaining >= MIN_DEPOSIT, "Remaining must be 0 or >= 1000 BIE");

        // 先领取待结算利息
        uint256 pendingInterest = calculatePendingInterest(msg.sender);
        if (pendingInterest > 0 && interestPool >= pendingInterest) {
            deposits[msg.sender].totalEarned += pendingInterest;
            interestPool -= pendingInterest;
            payable(msg.sender).transfer(pendingInterest);
            emit InterestClaimed(msg.sender, pendingInterest, block.timestamp);
        }

        // 更新存款信息
        deposits[msg.sender].amount = remaining;
        deposits[msg.sender].lastClaimAt = block.timestamp;

        if (remaining == 0) {
            // 全部提取，重置存款时间
            deposits[msg.sender].depositedAt = 0;
        }

        totalDeposits -= amount;

        // 转出 BIE
        payable(msg.sender).transfer(amount);

        emit Withdrawn(msg.sender, amount, block.timestamp);
    }

    /**
     * @dev 领取利息
     */
    function claimInterest() external nonReentrant {
        uint256 pendingInterest = calculatePendingInterest(msg.sender);
        require(pendingInterest > 0, "No pending interest");
        require(interestPool >= pendingInterest, "Insufficient interest pool");

        deposits[msg.sender].totalEarned += pendingInterest;
        deposits[msg.sender].lastClaimAt = block.timestamp;
        interestPool -= pendingInterest;

        payable(msg.sender).transfer(pendingInterest);

        emit InterestClaimed(msg.sender, pendingInterest, block.timestamp);
    }

    /**
     * @dev 计算待领取利息
     * @param user 用户地址
     */
    function calculatePendingInterest(address user) public view returns (uint256) {
        DepositInfo memory info = deposits[user];
        if (info.amount == 0) return 0;

        uint256 timeElapsed = block.timestamp - info.lastClaimAt;
        uint256 hoursElapsed = timeElapsed / 3600;

        if (hoursElapsed == 0) return 0;

        // 利息 = 本金 * 小时数 * 每小时利率
        // = amount * hours * (850 / 87600000)
        uint256 interest = (info.amount * hoursElapsed * INTEREST_RATE_NUMERATOR) / INTEREST_RATE_DENOMINATOR;

        return interest;
    }

    /**
     * @dev 获取用户存款信息
     * @param user 用户地址
     */
    function getDepositInfo(address user) external view returns (
        uint256 amount,
        uint256 depositedAt,
        uint256 lastClaimAt,
        uint256 totalEarned,
        uint256 pendingInterest
    ) {
        DepositInfo memory info = deposits[user];
        return (
            info.amount,
            info.depositedAt,
            info.lastClaimAt,
            info.totalEarned,
            calculatePendingInterest(user)
        );
    }

    /**
     * @dev 获取合约统计信息
     */
    function getStats() external view returns (
        uint256 _totalDeposits,
        uint256 _interestPool,
        uint256 _apy
    ) {
        return (totalDeposits, interestPool, APY);
    }

    /**
     * @dev 向利息池注资（发送原生 BIE）
     */
    function fundInterestPool() external payable {
        require(msg.value > 0, "Amount must be greater than 0");
        interestPool += msg.value;
        emit InterestPoolFunded(msg.sender, msg.value);
    }

    /**
     * @dev 紧急提取利息池（仅管理员）
     * @param amount 提取金额
     */
    function emergencyWithdrawInterestPool(uint256 amount) external onlyOwner {
        require(amount <= interestPool, "Insufficient interest pool");
        interestPool -= amount;
        payable(msg.sender).transfer(amount);
    }

    /**
     * @dev 接收原生 BIE
     */
    receive() external payable {
        // 直接接收的 BIE 进入利息池
        interestPool += msg.value;
        emit InterestPoolFunded(msg.sender, msg.value);
    }
}
