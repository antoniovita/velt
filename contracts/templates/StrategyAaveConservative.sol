// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IStrategy} from "../interfaces/IStrategy.sol";
import {IAavePool} from "../interfaces/IAavePool.sol";
import {IAToken} from "../interfaces/IAToken.sol";

import {Modifiers} from "../Modifiers.sol";

contract StrategyAaveConservative is IStrategy, Modifiers {
    using SafeERC20 for IERC20;

    bool public initialized;
    address public override asset;
    address public override vault;

//interfaces
    IAavePool public pool;
    IAToken public aToken;

//modifiers
    modifier onlyVault() {
        if (msg.sender != vault) revert NotVault();
        _;
    }

    modifier isInitialized() {
        if (!initialized) revert NotInitialized();
        _;
    }

    modifier alreadyInitialized() {
        if (initialized) revert AlreadyInitialized();
        _;
    }

//main functions
    function initialize(address asset_, address vault_, bytes calldata initData)
        external
        override
        validAddress(asset_)
        validAddress(vault_)
        alreadyInitialized()
    {
        (address pool_, address aToken_) = abi.decode(initData, (address, address));

        if (pool_ == address(0) || aToken_ == address(0)) revert InvalidAddress();

        initialized = true;

        asset = asset_;
        vault = vault_;
        pool = IAavePool(pool_);
        aToken = IAToken(aToken_);

        aToken.balanceOf(address(this));

        emit Initialized(asset_, vault_);
    }

    function allocate(uint256 assets) external override onlyVault isInitialized {
        if (assets == 0) return;
        IERC20(asset).forceApprove(address(pool), assets);
        pool.supply(asset, assets, address(this), 0);
        emit Allocated(assets);
    }

    function deallocate(uint256 assets) external override onlyVault isInitialized {
        if (assets == 0) return;
        pool.withdraw(asset, assets, vault);
        emit Deallocated(assets);
    }

    function totalManagedAssets() external view override isInitialized returns (uint256) {
        return aToken.balanceOf(address(this));
    }
}
