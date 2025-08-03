// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import {Script, console} from "forge-std/Script.sol";
import {MyToken} from "../src/MyToken.sol";

contract MyTokenScript is Script {
    MyToken public token;
    
    function setUp() public {}
    
    function run() public {
        // Remove the environment variable dependency
        vm.startBroadcast();
        
        // 部署代币合约
        token = new MyToken(
            "MyToken",      // 代币名称
            "MTK",          // 代币符号
            18,             // 小数位数
            1000000,        // 总供应量 (1,000,000 MTK)
            msg.sender      // 所有者地址
        );
        
        console.log("MyToken deployed to:", address(token));
        console.log("Token name:", token.name());
        console.log("Token symbol:", token.symbol());
        console.log("Token decimals:", token.decimals());
        console.log("Total supply:", token.totalSupply());
        console.log("Owner balance:", token.balanceOf(msg.sender));
        
        vm.stopBroadcast();
    }
}