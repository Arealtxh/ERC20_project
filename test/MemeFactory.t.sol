// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../src/MemeFactory.sol";
import "../src/MemeToken.sol";

contract MemeFactoryTest is Test {
    MemeFactory public factory;
    address public platform;
    address public creator;
    address public user1;
    address public user2;
    
    // 测试参数
    string constant SYMBOL = "PEPE";
    uint256 constant TOTAL_SUPPLY = 1000000 * 1e18;
    uint256 constant PER_MINT = 1000; // 每次铸造1000个最小单位 (0.000000000000001 token)
    uint256 constant PRICE = 1e12; // 每个最小单位价格 (1e12 wei)
    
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
    
    function setUp() public {
        // 设置测试账户
        platform = makeAddr("platform");
        creator = makeAddr("creator");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        
        // 给测试账户一些ETH
        vm.deal(creator, 100 ether);
        vm.deal(user1, 100 ether);
        vm.deal(user2, 100 ether);
        
        // 部署工厂合约
        factory = new MemeFactory(platform);
    }
    
    function testDeployMeme() public {
        vm.startPrank(creator);
        
        // 测试部署Meme代币
        vm.expectEmit(true, false, false, true);
        emit MemeDeployed(creator, address(0), SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        // 验证部署结果
        assertNotEq(memeToken, address(0));
        assertEq(factory.getDeployedMemesCount(), 1);
        assertEq(factory.deployedMemes(0), memeToken);
        assertEq(factory.memeToCreator(memeToken), creator);
        
        // 验证创建者的Meme列表
        address[] memory creatorMemes = factory.getCreatorMemes(creator);
        assertEq(creatorMemes.length, 1);
        assertEq(creatorMemes[0], memeToken);
        
        vm.stopPrank();
    }
    
    function testMemeTokenParameters() public {
        vm.startPrank(creator);
        
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        MemeToken meme = MemeToken(memeToken);
        
        // 验证代币参数
        assertEq(meme.name(), string(abi.encodePacked("Meme ", SYMBOL)));
        assertEq(meme.symbol(), SYMBOL);
        assertEq(meme.TOTAL_SUPPLY(), TOTAL_SUPPLY);
        assertEq(meme.PER_MINT(), PER_MINT);
        assertEq(meme.PRICE(), PRICE);
        assertEq(meme.CREATOR(), creator);
        assertEq(meme.PLATFORM(), platform);
        assertEq(meme.totalMinted(), 0);
        assertEq(meme.remainingSupply(), TOTAL_SUPPLY);
        assertFalse(meme.isSoldOut());
        
        vm.stopPrank();
    }
    
    function testMintMeme() public {
        // 部署Meme代币
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        MemeToken meme = MemeToken(memeToken);
        uint256 mintCost = meme.getMintCost();
        
        // 记录初始余额
        uint256 platformBalanceBefore = platform.balance;
        uint256 creatorBalanceBefore = creator.balance;
        uint256 user1BalanceBefore = user1.balance;
        
        // 用户1铸造代币
        vm.startPrank(user1);
        
        vm.expectEmit(true, true, false, true);
        emit MemeMinted(memeToken, user1, PER_MINT, mintCost);
        
        factory.mintMeme{value: mintCost}(memeToken);
        
        // 验证代币余额
        assertEq(meme.balanceOf(user1), PER_MINT);
        assertEq(meme.totalMinted(), PER_MINT);
        assertEq(meme.remainingSupply(), TOTAL_SUPPLY - PER_MINT);
        
        // 验证费用分配
        uint256 platformFee = mintCost / 100; // 1%
        uint256 creatorFee = mintCost - platformFee; // 99%
        
        assertEq(platform.balance, platformBalanceBefore + platformFee);
        assertEq(creator.balance, creatorBalanceBefore + creatorFee);
        assertEq(user1.balance, user1BalanceBefore - mintCost);
        
        vm.stopPrank();
    }
    
    function testMintMemeWithExcessPayment() public {
        // 部署Meme代币
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        MemeToken meme = MemeToken(memeToken);
        uint256 mintCost = meme.getMintCost();
        uint256 excessPayment = 0.5 ether;
        
        // 记录初始余额
        uint256 user1BalanceBefore = user1.balance;
        
        // 用户1支付超额费用铸造代币
        vm.prank(user1);
        factory.mintMeme{value: mintCost + excessPayment}(memeToken);
        
        // 验证多余的ETH被退还
        assertEq(user1.balance, user1BalanceBefore - mintCost);
        assertEq(meme.balanceOf(user1), PER_MINT);
    }
    
    function testMultipleMints() public {
        // 部署Meme代币
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        MemeToken meme = MemeToken(memeToken);
        uint256 mintCost = meme.getMintCost();
        
        // 用户1铸造
        vm.prank(user1);
        factory.mintMeme{value: mintCost}(memeToken);
        
        // 用户2铸造
        vm.prank(user2);
        factory.mintMeme{value: mintCost}(memeToken);
        
        // 验证结果
        assertEq(meme.balanceOf(user1), PER_MINT);
        assertEq(meme.balanceOf(user2), PER_MINT);
        assertEq(meme.totalMinted(), PER_MINT * 2);
        assertEq(meme.remainingSupply(), TOTAL_SUPPLY - PER_MINT * 2);
    }
    
    function testMintExceedsTotalSupply() public {
        // 部署小供应量的Meme代币
        uint256 smallSupply = PER_MINT * 2; // 只能铸造2次
        
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, smallSupply, PER_MINT, PRICE);
        
        MemeToken meme = MemeToken(memeToken);
        uint256 mintCost = meme.getMintCost();
        
        // 第一次铸造
        vm.prank(user1);
        factory.mintMeme{value: mintCost}(memeToken);
        
        // 第二次铸造
        vm.prank(user2);
        factory.mintMeme{value: mintCost}(memeToken);
        
        // 验证已售罄
        assertTrue(meme.isSoldOut());
        assertEq(meme.remainingSupply(), 0);
        
        // 第三次铸造应该失败
        vm.prank(user1);
        vm.expectRevert("Exceeds total supply");
        factory.mintMeme{value: mintCost}(memeToken);
    }
    
    function testInsufficientPayment() public {
        // 部署Meme代币
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        MemeToken meme = MemeToken(memeToken);
        uint256 mintCost = meme.getMintCost();
        
        // 支付不足应该失败
        vm.prank(user1);
        vm.expectRevert("Insufficient payment");
        factory.mintMeme{value: mintCost - 1}(memeToken);
    }
    
    function testGetMemeInfo() public {
        // 部署Meme代币
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        // 获取Meme信息
        (
            string memory name,
            string memory symbol,
            uint256 totalSupply,
            uint256 perMint,
            uint256 price,
            uint256 totalMinted,
            address memeCreator,
            bool isSoldOut
        ) = factory.getMemeInfo(memeToken);
        
        // 验证信息
        assertEq(name, string(abi.encodePacked("Meme ", SYMBOL)));
        assertEq(symbol, SYMBOL);
        assertEq(totalSupply, TOTAL_SUPPLY);
        assertEq(perMint, PER_MINT);
        assertEq(price, PRICE);
        assertEq(totalMinted, 0);
        assertEq(memeCreator, creator);
        assertFalse(isSoldOut);
    }
    
    function testInvalidDeployParameters() public {
        vm.startPrank(creator);
        
        // 空符号
        vm.expectRevert("Symbol cannot be empty");
        factory.deployMeme("", TOTAL_SUPPLY, PER_MINT, PRICE);
        
        // 总供应量为0
        vm.expectRevert("Total supply must be greater than 0");
        factory.deployMeme(SYMBOL, 0, PER_MINT, PRICE);
        
        // 每次铸造数量为0
        vm.expectRevert("Per mint amount must be greater than 0");
        factory.deployMeme(SYMBOL, TOTAL_SUPPLY, 0, PRICE);
        
        // 每次铸造数量超过总供应量
        vm.expectRevert("Per mint amount cannot exceed total supply");
        factory.deployMeme(SYMBOL, TOTAL_SUPPLY, TOTAL_SUPPLY + 1, PRICE);
        
        vm.stopPrank();
    }
    
    function testFeeDistribution() public {
        // 部署Meme代币
        vm.prank(creator);
        address memeToken = factory.deployMeme(SYMBOL, TOTAL_SUPPLY, PER_MINT, PRICE);
        
        MemeToken meme = MemeToken(memeToken);
        uint256 mintCost = meme.getMintCost();
        
        // 计算预期费用
        uint256 expectedPlatformFee = mintCost / 100; // 1%
        uint256 expectedCreatorFee = mintCost - expectedPlatformFee; // 99%
        
        // 记录初始余额
        uint256 platformBalanceBefore = platform.balance;
        uint256 creatorBalanceBefore = creator.balance;
        
        // 铸造代币
        vm.prank(user1);
        factory.mintMeme{value: mintCost}(memeToken);
        
        // 验证费用分配精确性
        assertEq(platform.balance - platformBalanceBefore, expectedPlatformFee);
        assertEq(creator.balance - creatorBalanceBefore, expectedCreatorFee);
        
        // 验证总费用等于支付金额
        assertEq(expectedPlatformFee + expectedCreatorFee, mintCost);
    }
}