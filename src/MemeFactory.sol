// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "@openzeppelin/contracts/proxy/Clones.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./MemeToken.sol";

/**
 * @title MemeFactory
 * @dev 使用最小代理模式创建Meme代币的工厂合约
 */
contract MemeFactory is Ownable, ReentrancyGuard {
    using Clones for address;
    
    // 模板合约地址
    address public immutable MEME_TOKEN_IMPLEMENTATION;
    
    // 平台方地址
    address public platformAddress;
    
    // 已部署的Meme代币列表
    address[] public deployedMemes;
    
    // 创建者到其Meme代币的映射
    mapping(address => address[]) public creatorToMemes;
    
    // Meme代币地址到创建者的映射
    mapping(address => address) public memeToCreator;
    
    // 事件
    event MemeDeployed(
        address indexed creator,
        address indexed memeToken,
        string symbol,
        uint256 totalSupply,
        uint256 perMint,
        uint256 price
    );
    
    event MemeMinted(
        address indexed memeToken,
        address indexed minter,
        uint256 amount,
        uint256 cost
    );
    
    /**
     * @dev 构造函数
     * @param platformAddress_ 平台方地址
     */
    constructor(address platformAddress_) Ownable(msg.sender) {
        require(platformAddress_ != address(0), "Platform address cannot be zero");
        platformAddress = platformAddress_;
        
        // 部署模板合约
        MEME_TOKEN_IMPLEMENTATION = address(new MemeToken());
    }
    
    /**
     * @dev 部署新的Meme代币
     * @param symbol 代币符号
     * @param totalSupply 总供应量
     * @param perMint 每次铸造数量
     * @param price 每个代币价格(wei)
     * @return memeToken 新部署的Meme代币地址
     */
    function deployMeme(
        string memory symbol,
        uint256 totalSupply,
        uint256 perMint,
        uint256 price
    ) external returns (address memeToken) {
        require(bytes(symbol).length > 0, "Symbol cannot be empty");
        require(totalSupply > 0, "Total supply must be greater than 0");
        require(perMint > 0, "Per mint amount must be greater than 0");
        require(perMint <= totalSupply, "Per mint amount cannot exceed total supply");
        
        // 使用最小代理克隆模板合约
        memeToken = MEME_TOKEN_IMPLEMENTATION.clone();
        
        // 初始化克隆的合约
        MemeToken(memeToken).initialize(
            symbol,
            totalSupply,
            perMint,
            price,
            msg.sender,
            platformAddress
        );
        
        // 记录部署信息
        deployedMemes.push(memeToken);
        creatorToMemes[msg.sender].push(memeToken);
        memeToCreator[memeToken] = msg.sender;
        
        emit MemeDeployed(
            msg.sender,
            memeToken,
            symbol,
            totalSupply,
            perMint,
            price
        );
        
        return memeToken;
    }
    
    /**
     * @dev 铸造Meme代币
     * @param tokenAddr Meme代币合约地址
     */
    function mintMeme(address tokenAddr) external payable nonReentrant {
        require(tokenAddr != address(0), "Token address cannot be zero");
        require(memeToCreator[tokenAddr] != address(0), "Token not deployed by this factory");
        
        MemeToken meme = MemeToken(tokenAddr);
        uint256 totalCost = meme.PER_MINT() * meme.PRICE();
        require(msg.value >= totalCost, "Insufficient payment");
        
        // 计算费用分配
        uint256 platformFee = totalCost / 100;  // 1%给平台
        uint256 creatorFee = totalCost - platformFee;  // 99%给创建者
        
        // 铸造代币（不发送ETH给MemeToken合约）
        meme.mintMeme(msg.sender);
        
        // 分配费用
        if (platformFee > 0) {
            (bool platformSuccess, ) = platformAddress.call{value: platformFee}("");
            require(platformSuccess, "Platform fee transfer failed");
        }
        
        if (creatorFee > 0) {
            (bool creatorSuccess, ) = meme.CREATOR().call{value: creatorFee}("");
            require(creatorSuccess, "Creator fee transfer failed");
        }
        
        // 退还多余的ETH给用户
        if (msg.value > totalCost) {
            (bool refundSuccess, ) = msg.sender.call{value: msg.value - totalCost}("");
            require(refundSuccess, "Refund failed");
        }
        
        emit MemeMinted(
            tokenAddr,
            msg.sender,
            meme.PER_MINT(),
            totalCost
        );
    }
    
    /**
     * @dev 获取已部署的Meme代币总数
     */
    function getDeployedMemesCount() external view returns (uint256) {
        return deployedMemes.length;
    }
    
    /**
     * @dev 获取创建者的Meme代币列表
     * @param creator 创建者地址
     */
    function getCreatorMemes(address creator) external view returns (address[] memory) {
        return creatorToMemes[creator];
    }
    
    /**
     * @dev 获取创建者的Meme代币数量
     * @param creator 创建者地址
     */
    function getCreatorMemesCount(address creator) external view returns (uint256) {
        return creatorToMemes[creator].length;
    }
    
    /**
     * @dev 更新平台地址（仅限所有者）
     * @param newPlatformAddress 新的平台地址
     */
    function updatePlatformAddress(address newPlatformAddress) external onlyOwner {
        require(newPlatformAddress != address(0), "Platform address cannot be zero");
        platformAddress = newPlatformAddress;
    }
    
    /**
     * @dev 获取Meme代币信息
     * @param tokenAddr Meme代币地址
     */
    function getMemeInfo(address tokenAddr) external view returns (
        string memory name,
        string memory symbol,
        uint256 totalSupply,
        uint256 perMint,
        uint256 price,
        uint256 totalMinted,
        address creator,
        bool isSoldOut
    ) {
        require(memeToCreator[tokenAddr] != address(0), "Token not deployed by this factory");
        
        MemeToken meme = MemeToken(tokenAddr);
        return (
            meme.name(),
            meme.symbol(),
            meme.TOTAL_SUPPLY(),
            meme.PER_MINT(),
            meme.PRICE(),
            meme.totalMinted(),
            meme.CREATOR(),
            meme.isSoldOut()
        );
    }
}