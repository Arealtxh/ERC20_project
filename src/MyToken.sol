// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract MyToken is ERC20, Ownable {
    uint8 private _decimals;
    
    constructor(
        string memory name,
        string memory symbol,
        uint8 decimals_,
        uint256 totalSupply_,
        address owner
    ) ERC20(name, symbol) Ownable(owner) {
        _decimals = decimals_;
        _mint(owner, totalSupply_ * 10**decimals_);
    }
    
    function decimals() public view virtual override returns (uint8) {
        return _decimals;
    }
    
    // 只有owner可以铸造新代币
    function mint(address to, uint256 amount) public onlyOwner {
        _mint(to, amount);
    }
    
    // 只有owner可以销毁代币
    function burn(uint256 amount) public onlyOwner {
        _burn(msg.sender, amount);
    }
}