// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

/**
 * @title Auction Contract
 * @dev 荷兰式拍卖智能合约 - 用于交易对上架拍卖
 */
contract AuctionContract {
    IERC20 public bieToken;
    address public admin;
    address public feeCollector;
    
    struct Auction {
        string tradingPairSymbol;
        address creator;
        uint256 startTime;
        uint256 endTime;
        uint256 startPrice;
        uint256 reservePrice;
        address winner;
        uint256 finalPrice;
        bool active;
        bool executed;
    }
    
    mapping(uint256 => Auction) public auctions;
    uint256 public auctionCount;
    
    uint256 public constant AUCTION_DURATION = 1 hours;
    uint256 public constant CYCLE_DURATION = 8 hours;
    uint256 public lastCycleStart;
    
    event AuctionCreated(
        uint256 indexed auctionId,
        string tradingPairSymbol,
        address indexed creator,
        uint256 startPrice,
        uint256 reservePrice
    );
    
    event BidPlaced(
        uint256 indexed auctionId,
        address indexed bidder,
        uint256 amount
    );
    
    event AuctionWon(
        uint256 indexed auctionId,
        address indexed winner,
        uint256 finalPrice,
        string tradingPairSymbol
    );
    
    event NewCycleStarted(uint256 cycleStart);
    
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin");
        _;
    }
    
    constructor(address _bieToken, address _feeCollector) {
        bieToken = IERC20(_bieToken);
        admin = msg.sender;
        feeCollector = _feeCollector;
        lastCycleStart = block.timestamp;
    }
    
    /**
     * @dev 计算当前价格（荷兰式拍卖）
     */
    function getCurrentPrice(uint256 _auctionId) public view returns (uint256) {
        Auction memory auction = auctions[_auctionId];
        
        if (!auction.active || block.timestamp >= auction.endTime) {
            return auction.reservePrice;
        }
        
        if (block.timestamp <= auction.startTime) {
            return auction.startPrice;
        }
        
        uint256 elapsed = block.timestamp - auction.startTime;
        uint256 duration = auction.endTime - auction.startTime;
        uint256 priceRange = auction.startPrice - auction.reservePrice;
        
        // 线性降价
        uint256 priceDecrease = (priceRange * elapsed) / duration;
        return auction.startPrice - priceDecrease;
    }
    
    /**
     * @dev 创建拍卖
     */
    function createAuction(
        string memory _tradingPairSymbol,
        uint256 _startPrice,
        uint256 _reservePrice
    ) public returns (uint256) {
        require(_startPrice > _reservePrice, "Invalid price range");
        require(bytes(_tradingPairSymbol).length > 0, "Invalid symbol");
        
        uint256 auctionId = auctionCount++;
        
        auctions[auctionId] = Auction({
            tradingPairSymbol: _tradingPairSymbol,
            creator: msg.sender,
            startTime: block.timestamp,
            endTime: block.timestamp + AUCTION_DURATION,
            startPrice: _startPrice,
            reservePrice: _reservePrice,
            winner: address(0),
            finalPrice: 0,
            active: true,
            executed: false
        });
        
        emit AuctionCreated(
            auctionId,
            _tradingPairSymbol,
            msg.sender,
            _startPrice,
            _reservePrice
        );
        
        return auctionId;
    }
    
    /**
     * @dev 参与竞拍
     */
    function placeBid(uint256 _auctionId) public {
        Auction storage auction = auctions[_auctionId];
        
        require(auction.active, "Auction not active");
        require(block.timestamp < auction.endTime, "Auction expired");
        require(auction.winner == address(0), "Already sold");
        
        uint256 currentPrice = getCurrentPrice(_auctionId);
        
        // 转移 BIE 代币到费用收集器
        require(
            bieToken.transferFrom(msg.sender, feeCollector, currentPrice),
            "Payment failed"
        );
        
        // 标记拍卖为已售出
        auction.winner = msg.sender;
        auction.finalPrice = currentPrice;
        auction.active = false;
        auction.executed = true;
        
        emit BidPlaced(_auctionId, msg.sender, currentPrice);
        emit AuctionWon(_auctionId, msg.sender, currentPrice, auction.tradingPairSymbol);
    }
    
    /**
     * @dev 检查并开始新周期
     */
    function checkAndStartNewCycle() public {
        if (block.timestamp >= lastCycleStart + CYCLE_DURATION) {
            lastCycleStart = block.timestamp;
            emit NewCycleStarted(lastCycleStart);
        }
    }
    
    /**
     * @dev 取消过期的拍卖
     */
    function cancelExpiredAuction(uint256 _auctionId) public {
        Auction storage auction = auctions[_auctionId];
        
        require(auction.active, "Auction not active");
        require(block.timestamp >= auction.endTime, "Not expired yet");
        require(auction.winner == address(0), "Already sold");
        
        auction.active = false;
    }
    
    /**
     * @dev 获取活跃拍卖数量
     */
    function getActiveAuctionsCount() public view returns (uint256) {
        uint256 count = 0;
        for (uint256 i = 0; i < auctionCount; i++) {
            if (auctions[i].active && block.timestamp < auctions[i].endTime) {
                count++;
            }
        }
        return count;
    }
    
    /**
     * @dev 获取拍卖详情
     */
    function getAuction(uint256 _auctionId) public view returns (
        string memory tradingPairSymbol,
        address creator,
        uint256 startTime,
        uint256 endTime,
        uint256 currentPrice,
        address winner,
        uint256 finalPrice,
        bool active
    ) {
        Auction memory auction = auctions[_auctionId];
        return (
            auction.tradingPairSymbol,
            auction.creator,
            auction.startTime,
            auction.endTime,
            getCurrentPrice(_auctionId),
            auction.winner,
            auction.finalPrice,
            auction.active
        );
    }
    
    /**
     * @dev 更新管理员
     */
    function updateAdmin(address _newAdmin) public onlyAdmin {
        require(_newAdmin != address(0), "Invalid address");
        admin = _newAdmin;
    }
    
    /**
     * @dev 更新费用收集器
     */
    function updateFeeCollector(address _newCollector) public onlyAdmin {
        require(_newCollector != address(0), "Invalid address");
        feeCollector = _newCollector;
    }
}
