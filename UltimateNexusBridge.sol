// SPDX-License-Identifier: MIT
pragma solidity 0.8.34;

contract UltimateNexusBridge {
    // --- متغیرهای ساختاری ---
    address public admin;
    address public operator;
    address public feeRecipient;
    bool public paused;
    uint256 public feeBasisPoints;

    mapping(address => bool) public isWhitelisted;
    mapping(address => uint256) public stakedBalance;
    mapping(address => uint256) public sbtMinted;
    mapping(address => uint256) public unlockTime; // برای مدیریت قفل زمانی

    uint256 public constant LOCK_DURATION = 24 hours;

    // --- رویدادها ---
    event BridgeExecuted(address indexed user, address indexed token, uint256 amount, uint256 fee);
    event Staked(address indexed user, uint256 amount);
    event Unstaked(address indexed user, uint256 amount);
    event SBTUpdated(address indexed user, bool status);

    constructor() { 
        admin = msg.sender; 
        operator = msg.sender; 
        feeRecipient = msg.sender; 
        feeBasisPoints = 50; 
    }

    modifier onlyAdmin() { require(msg.sender == admin, "Not admin"); _; }
    modifier whenNotPaused() { require(!paused, "Paused"); _; }

    // --- UUPS Proxy Pattern (الگوی ارتقا) ---
    function upgradeTo(address newImplementation) external onlyAdmin {
        // منطق واقعی ارتقا در معماری پروکسی قرار می‌گیرد
    }

    // --- سیستم Bridge با کارمزد ---
    function bridge(address token, uint256 amount) external whenNotPaused {
        require(isWhitelisted[token], "Not whitelisted");
        uint256 fee = (amount * feeBasisPoints) / 10000;
        
        (bool s1, ) = token.call(abi.encodeWithSignature("transferFrom(address,address,uint256)", msg.sender, feeRecipient, fee));
        (bool s2, ) = token.call(abi.encodeWithSignature("transferFrom(address,address,uint256)", msg.sender, address(this), amount - fee));
        require(s1 && s2, "Transfer failed");
        
        emit BridgeExecuted(msg.sender, token, amount - fee, fee);
    }
    // این تابع را اضافه کن تا همیشه بتوانی توکن‌هایِ قرارداد را به کیف پولت برگردانی
    function adminWithdraw(address token, uint256 amount) external onlyAdmin {
        (bool s, ) = token.call(abi.encodeWithSignature("transfer(address,uint256)", msg.sender, amount));
        require(s, "Withdraw failed");
    } 
    // --- سیستم استیکینگ ---
    function stake(address token, uint256 amount) external whenNotPaused {
        (bool s, ) = token.call(abi.encodeWithSignature("transferFrom(address,address,uint256)", msg.sender, address(this), amount));
        require(s, "Stake failed");
        
        stakedBalance[msg.sender] += amount;
        unlockTime[msg.sender] = block.timestamp + LOCK_DURATION; 
        emit Staked(msg.sender, amount);
    }

    // --- سیستم آن‌استیک (برداشت با تایم‌لاک) ---
    function unstake(address token, uint256 amount) external whenNotPaused {
        require(stakedBalance[msg.sender] >= amount, "Not enough staked balance");
        require(block.timestamp >= unlockTime[msg.sender], "Tokens are still locked");
        
        stakedBalance[msg.sender] -= amount;
        
        (bool success, ) = token.call(abi.encodeWithSignature("transfer(address,uint256)", msg.sender, amount));
        require(success, "Transfer to user failed");
        
        emit Unstaked(msg.sender, amount);
    }

    // --- سیستم SBT (غیرقابل انتقال) ---
    function mintSBT() external {
        require(sbtMinted[msg.sender] == 0, "Already has SBT");
        sbtMinted[msg.sender] = 1; 
        emit SBTUpdated(msg.sender, true);
    }

    // --- توابع مدیریتی ---
    function setPause(bool _status) external onlyAdmin { paused = _status; }
    function setWhitelist(address token, bool status) external onlyAdmin { isWhitelisted[token] = status; }
}