// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "../lib/openzeppelin-contracts-upgradeable/contracts/token/ERC20/ERC20Upgradeable.sol";
import "../lib/openzeppelin-contracts-upgradeable/contracts/access/OwnableUpgradeable.sol";
import "../lib/openzeppelin-contracts-upgradeable/contracts/utils/ReentrancyGuardUpgradeable.sol";
import "../lib/openzeppelin-contracts-upgradeable/contracts/proxy/utils/Initializable.sol";

/**
 * @title MemeToken
 * @dev Meme代币合约，支持按需铸造和费用分配
 */
contract MemeToken is Initializable, ERC20Upgradeable, OwnableUpgradeable, ReentrancyGuardUpgradeable {
    // 代币参数
    uint256 public TOTAL_SUPPLY;     // 总供应量
    uint256 public PER_MINT;         // 每次铸造数量
    uint256 public PRICE;            // 每个代币价格(wei)
    
    // 地址
    address public CREATOR;          // Meme创建者
    address public PLATFORM;        // 平台方地址
    address public factory;          // 工厂合约地址
    
    // 状态变量
    uint256 public totalMinted;                // 已铸造总量
    
    // 事件
    event MemeTokenMinted(address indexed to, uint256 amount, uint256 cost);
    event FeesDistributed(address indexed platform, uint256 platformFee, address indexed creator, uint256 creatorFee);
    
    /**
     * @dev 构造函数（用于模板合约）
     */
    constructor() {
        // 禁用初始化器，防止模板合约被初始化
        _disableInitializers();
    }
    
    /**
     * @dev 初始化函数（用于代理合约）
     * @param symbol_ 代币符号
     * @param totalSupply_ 总供应量
     * @param perMint_ 每次铸造数量
     * @param price_ 每个代币价格
     * @param creator_ Meme创建者地址
     * @param platform_ 平台方地址
     */
    function initialize(
        string memory symbol_,
        uint256 totalSupply_,
        uint256 perMint_,
        uint256 price_,
        address creator_,
        address platform_
    ) external initializer {
        require(totalSupply_ > 0, "Total supply must be greater than 0");
        require(perMint_ > 0, "Per mint amount must be greater than 0");
        require(perMint_ <= totalSupply_, "Per mint amount cannot exceed total supply");
        require(creator_ != address(0), "Creator cannot be zero address");
        require(platform_ != address(0), "Platform cannot be zero address");
        
        // 初始化ERC20
        __ERC20_init(string(abi.encodePacked("Meme ", symbol_)), symbol_);
        
        // 初始化Ownable
        __Ownable_init(creator_);
        
        // 初始化ReentrancyGuard
        __ReentrancyGuard_init();
        
        // 设置参数
        TOTAL_SUPPLY = totalSupply_;
        PER_MINT = perMint_;
        PRICE = price_;
        CREATOR = creator_;
        PLATFORM = platform_;
        factory = msg.sender;  // 设置调用者（工厂合约）为factory
        totalMinted = 0;
    }
    
    /**
     * @dev 铸造Meme代币（只能由工厂合约调用）
     * @param to 接收代币的地址
     */
    function mintMeme(address to) external {
        require(msg.sender == factory, "Only factory can mint");
        require(to != address(0), "Cannot mint to zero address");
        require(totalMinted + PER_MINT <= TOTAL_SUPPLY, "Exceeds total supply");
        
        // 铸造代币
        _mint(to, PER_MINT);
        totalMinted += PER_MINT;
        
        uint256 totalCost = PER_MINT * PRICE;
        emit MemeTokenMinted(to, PER_MINT, totalCost);
    }
    
    /**
     * @dev 获取剩余可铸造数量
     */
    function remainingSupply() external view returns (uint256) {
        return TOTAL_SUPPLY - totalMinted;
    }
    
    /**
     * @dev 检查是否已售罄
     */
    function isSoldOut() external view returns (bool) {
        return totalMinted >= TOTAL_SUPPLY;
    }
    
    /**
     * @dev 获取铸造一次所需的总费用
     */
    function getMintCost() external view returns (uint256) {
        return PER_MINT * PRICE;
    }
}