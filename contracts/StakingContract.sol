// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

/**
 * @title Staking Contract
 * @dev BIE 质押合约 - 用于节点资格获取
 * 
 * 节点类型：
 * - 记账节点：23个，需要物理机，质押100万BIE
 * - 生态节点：100个，只需地址，质押100万BIE
 * - 候选记账节点：100-1000个，质押100万BIE
 * - 候选生态节点：2000个，质押100万BIE
 * - 委员会：7个，特殊选举
 */
contract StakingContract {
    IERC20 public bieToken;
    address public admin;
    
    // 节点类型
    enum NodeType {
        None,
        Accounting,           // 记账节点
        Ecosystem,            // 生态节点
        CandidateAccounting,  // 候选记账节点
        CandidateEcosystem    // 候选生态节点
    }
    
    // 质押信息
    struct StakeInfo {
        uint256 amount;
        uint256 stakedAt;
        uint256 unstakeRequestedAt;
        NodeType nodeType;
        string nodeInfo;  // 节点信息（IP、端口等）
        bool approved;    // 是否通过委员会审核
        uint256 votes;    // 获得的投票数
    }
    
    // 节点配置常量
    uint256 public constant STAKE_AMOUNT = 1_000_000 * 10**18;  // 100万 BIE
    uint256 public constant VOTE_UNIT = 10 * 10**18;             // 10 BIE
    uint256 public constant UNSTAKE_LOCK_PERIOD = 30 days;      // 30天锁定期
    uint256 public constant MAX_ACCOUNTING_NODES = 23;
    uint256 public constant MAX_ECOSYSTEM_NODES = 100;
    uint256 public constant MAX_CANDIDATE_ACCOUNTING = 1000;
    uint256 public constant MAX_CANDIDATE_ECOSYSTEM = 2000;
    
    // 区块奖励
    uint256 public constant BLOCK_REWARD = 8 * 10**18;  // 8 BIE
    uint256 public constant REWARD_ACCOUNTING = 50;      // 50%
    uint256 public constant REWARD_ECOSYSTEM = 35;       // 35%
    uint256 public constant REWARD_CANDIDATE_ACC = 10;   // 10%
    uint256 public constant REWARD_CANDIDATE_ECO = 5;    // 5%
    
    // 存储
    mapping(address => StakeInfo) public stakes;
    mapping(address => mapping(address => uint256)) public votes;  // voter => candidate => amount
    mapping(address => uint256) public pendingRewards;
    
    address[] public accountingNodes;
    address[] public ecosystemNodes;
    address[] public candidateAccountingNodes;
    address[] public candidateEcosystemNodes;
    address[] public committeeMembers;
    
    // 事件
    event Staked(address indexed user, uint256 amount, NodeType nodeType);
    event Unstaked(address indexed user, uint256 amount);
    event UnstakeRequested(address indexed user, uint256 unlockTime);
    event Voted(address indexed voter, address indexed candidate, uint256 amount);
    event NodeApproved(address indexed node, NodeType nodeType);
    event NodeRejected(address indexed node);
    event RewardsClaimed(address indexed user, uint256 amount);
    event RewardsDistributed(uint256 blockNumber, uint256 totalReward);
    
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin");
        _;
    }
    
    modifier onlyCommittee() {
        bool isCommittee = false;
        for (uint i = 0; i < committeeMembers.length; i++) {
            if (committeeMembers[i] == msg.sender) {
                isCommittee = true;
                break;
            }
        }
        require(isCommittee, "Only committee");
        _;
    }
    
    constructor(address _bieToken) {
        bieToken = IERC20(_bieToken);
        admin = msg.sender;
        
        // 初始化委员会（后续可通过治理修改）
        committeeMembers.push(msg.sender);
    }
    
    /**
     * @dev 质押 BIE 申请成为节点
     */
    function stake(NodeType _nodeType, string memory _nodeInfo) external {
        require(_nodeType != NodeType.None, "Invalid node type");
        require(stakes[msg.sender].amount == 0, "Already staked");
        require(
            _nodeType == NodeType.CandidateAccounting || _nodeType == NodeType.CandidateEcosystem,
            "Can only stake as candidate"
        );
        
        // 检查候选节点数量限制
        if (_nodeType == NodeType.CandidateAccounting) {
            require(candidateAccountingNodes.length < MAX_CANDIDATE_ACCOUNTING, "Max candidate accounting nodes reached");
        } else if (_nodeType == NodeType.CandidateEcosystem) {
            require(candidateEcosystemNodes.length < MAX_CANDIDATE_ECOSYSTEM, "Max candidate ecosystem nodes reached");
        }
        
        // 转移质押金额
        require(
            bieToken.transferFrom(msg.sender, address(this), STAKE_AMOUNT),
            "Transfer failed"
        );
        
        // 记录质押信息
        stakes[msg.sender] = StakeInfo({
            amount: STAKE_AMOUNT,
            stakedAt: block.timestamp,
            unstakeRequestedAt: 0,
            nodeType: _nodeType,
            nodeInfo: _nodeInfo,
            approved: false,
            votes: 0
        });
        
        // 添加到候选节点列表
        if (_nodeType == NodeType.CandidateAccounting) {
            candidateAccountingNodes.push(msg.sender);
        } else if (_nodeType == NodeType.CandidateEcosystem) {
            candidateEcosystemNodes.push(msg.sender);
        }
        
        emit Staked(msg.sender, STAKE_AMOUNT, _nodeType);
    }
    
    /**
     * @dev 投票支持候选节点
     */
    function vote(address _candidate, uint256 _amount) external {
        require(_amount >= VOTE_UNIT && _amount % VOTE_UNIT == 0, "Invalid vote amount");
        require(stakes[_candidate].amount > 0, "Candidate not staked");
        require(!stakes[_candidate].approved, "Already approved");
        
        // 转移投票金额（BIE）
        require(
            bieToken.transferFrom(msg.sender, address(this), _amount),
            "Vote transfer failed"
        );
        
        // 记录投票
        votes[msg.sender][_candidate] += _amount;
        stakes[_candidate].votes += _amount;
        
        emit Voted(msg.sender, _candidate, _amount);
        
        // 检查是否达到审核通过标准（这里简化为委员会手动审核）
    }
    
    /**
     * @dev 委员会审核通过节点申请
     */
    function approveNode(address _node) external onlyCommittee {
        StakeInfo storage stakeInfo = stakes[_node];
        require(stakeInfo.amount > 0, "Node not staked");
        require(!stakeInfo.approved, "Already approved");
        
        stakeInfo.approved = true;
        
        // 从候选节点移动到正式节点
        if (stakeInfo.nodeType == NodeType.CandidateAccounting) {
            require(accountingNodes.length < MAX_ACCOUNTING_NODES, "Max accounting nodes reached");
            stakeInfo.nodeType = NodeType.Accounting;
            accountingNodes.push(_node);
            _removeFromArray(candidateAccountingNodes, _node);
        } else if (stakeInfo.nodeType == NodeType.CandidateEcosystem) {
            require(ecosystemNodes.length < MAX_ECOSYSTEM_NODES, "Max ecosystem nodes reached");
            stakeInfo.nodeType = NodeType.Ecosystem;
            ecosystemNodes.push(_node);
            _removeFromArray(candidateEcosystemNodes, _node);
        }
        
        emit NodeApproved(_node, stakeInfo.nodeType);
    }
    
    /**
     * @dev 请求解除质押
     */
    function requestUnstake() external {
        StakeInfo storage stakeInfo = stakes[msg.sender];
        require(stakeInfo.amount > 0, "Not staked");
        require(stakeInfo.unstakeRequestedAt == 0, "Already requested");
        
        stakeInfo.unstakeRequestedAt = block.timestamp;
        
        emit UnstakeRequested(msg.sender, block.timestamp + UNSTAKE_LOCK_PERIOD);
    }
    
    /**
     * @dev 解除质押
     */
    function unstake() external {
        StakeInfo storage stakeInfo = stakes[msg.sender];
        require(stakeInfo.amount > 0, "Not staked");
        require(stakeInfo.unstakeRequestedAt > 0, "Must request unstake first");
        require(
            block.timestamp >= stakeInfo.unstakeRequestedAt + UNSTAKE_LOCK_PERIOD,
            "Lock period not finished"
        );
        
        uint256 amount = stakeInfo.amount;
        
        // 从节点列表中移除
        if (stakeInfo.nodeType == NodeType.Accounting) {
            _removeFromArray(accountingNodes, msg.sender);
        } else if (stakeInfo.nodeType == NodeType.Ecosystem) {
            _removeFromArray(ecosystemNodes, msg.sender);
        } else if (stakeInfo.nodeType == NodeType.CandidateAccounting) {
            _removeFromArray(candidateAccountingNodes, msg.sender);
        } else if (stakeInfo.nodeType == NodeType.CandidateEcosystem) {
            _removeFromArray(candidateEcosystemNodes, msg.sender);
        }
        
        // 清除质押信息
        delete stakes[msg.sender];
        
        // 返还质押金额
        require(bieToken.transfer(msg.sender, amount), "Transfer failed");
        
        emit Unstaked(msg.sender, amount);
    }
    
    /**
     * @dev 分配区块奖励
     */
    function distributeBlockReward(uint256 _blockNumber) external onlyAdmin {
        uint256 totalReward = BLOCK_REWARD;
        
        // 记账节点奖励（50%）
        uint256 accountingReward = (totalReward * REWARD_ACCOUNTING) / 100;
        if (accountingNodes.length > 0) {
            uint256 perNode = accountingReward / accountingNodes.length;
            for (uint i = 0; i < accountingNodes.length; i++) {
                pendingRewards[accountingNodes[i]] += perNode;
            }
        }
        
        // 生态节点奖励（35%）
        uint256 ecosystemReward = (totalReward * REWARD_ECOSYSTEM) / 100;
        if (ecosystemNodes.length > 0) {
            uint256 perNode = ecosystemReward / ecosystemNodes.length;
            for (uint i = 0; i < ecosystemNodes.length; i++) {
                pendingRewards[ecosystemNodes[i]] += perNode;
            }
        }
        
        // 候选记账节点奖励（10%）
        uint256 candidateAccReward = (totalReward * REWARD_CANDIDATE_ACC) / 100;
        if (candidateAccountingNodes.length > 0) {
            uint256 perNode = candidateAccReward / candidateAccountingNodes.length;
            for (uint i = 0; i < candidateAccountingNodes.length; i++) {
                pendingRewards[candidateAccountingNodes[i]] += perNode;
            }
        }
        
        // 候选生态节点奖励（5%）
        uint256 candidateEcoReward = (totalReward * REWARD_CANDIDATE_ECO) / 100;
        if (candidateEcosystemNodes.length > 0) {
            uint256 perNode = candidateEcoReward / candidateEcosystemNodes.length;
            for (uint i = 0; i < candidateEcosystemNodes.length; i++) {
                pendingRewards[candidateEcosystemNodes[i]] += perNode;
            }
        }
        
        emit RewardsDistributed(_blockNumber, totalReward);
    }
    
    /**
     * @dev 领取奖励
     */
    function claimRewards() external {
        uint256 amount = pendingRewards[msg.sender];
        require(amount > 0, "No pending rewards");
        
        pendingRewards[msg.sender] = 0;
        require(bieToken.transfer(msg.sender, amount), "Transfer failed");
        
        emit RewardsClaimed(msg.sender, amount);
    }
    
    /**
     * @dev 获取节点信息
     */
    function getNodeInfo(address _node) external view returns (
        uint256 amount,
        uint256 stakedAt,
        NodeType nodeType,
        string memory nodeInfo,
        bool approved,
        uint256 votesReceived,
        uint256 pendingReward
    ) {
        StakeInfo memory info = stakes[_node];
        return (
            info.amount,
            info.stakedAt,
            info.nodeType,
            info.nodeInfo,
            info.approved,
            info.votes,
            pendingRewards[_node]
        );
    }
    
    /**
     * @dev 获取所有节点列表
     */
    function getAllNodes() external view returns (
        address[] memory accounting,
        address[] memory ecosystem,
        address[] memory candidateAcc,
        address[] memory candidateEco
    ) {
        return (
            accountingNodes,
            ecosystemNodes,
            candidateAccountingNodes,
            candidateEcosystemNodes
        );
    }
    
    /**
     * @dev 获取节点统计
     */
    function getNodeStats() external view returns (
        uint256 accountingCount,
        uint256 ecosystemCount,
        uint256 candidateAccCount,
        uint256 candidateEcoCount,
        uint256 totalStaked
    ) {
        uint256 total = 0;
        total += accountingNodes.length * STAKE_AMOUNT;
        total += ecosystemNodes.length * STAKE_AMOUNT;
        total += candidateAccountingNodes.length * STAKE_AMOUNT;
        total += candidateEcosystemNodes.length * STAKE_AMOUNT;
        
        return (
            accountingNodes.length,
            ecosystemNodes.length,
            candidateAccountingNodes.length,
            candidateEcosystemNodes.length,
            total
        );
    }
    
    /**
     * @dev 添加委员会成员
     */
    function addCommitteeMember(address _member) external onlyAdmin {
        require(_member != address(0), "Invalid address");
        committeeMembers.push(_member);
    }
    
    /**
     * @dev 内部函数：从数组中移除元素
     */
    function _removeFromArray(address[] storage _array, address _element) private {
        for (uint i = 0; i < _array.length; i++) {
            if (_array[i] == _element) {
                _array[i] = _array[_array.length - 1];
                _array.pop();
                break;
            }
        }
    }
}
