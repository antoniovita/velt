// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {ERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import {ERC4626Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC4626Upgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";

import {IStrategy} from "./interfaces/IStrategy.sol";
import {Modifiers} from "./Modifiers.sol";

//errors
error Paused();
error FullVault();
error InvalidLiquidityBps();
error InvalidCap();
error StrategyNotSet();
error StrategyAssetMismatch();

contract Velt is
    Initializable,
    ERC20Upgradeable,
    ERC4626Upgradeable,
    OwnableUpgradeable,
    ReentrancyGuardUpgradeable,
    Modifiers
{
    using SafeERC20 for IERC20;

    address public strategy;

    uint256 public maxTotalAssets;

    bool public paused;

    uint16 public liquidityBps;

//events
    event PausedSet(bool paused);
    event MaxTotalAssetsSet(uint256 cap);
    event LiquidityBpsSet(uint16 bps);
    event StrategySet(address indexed oldStrategy, address indexed newStrategy);

    constructor() {
        _disableInitializers();
    }


//modifiers
    modifier notPaused() {
        if (paused) revert Paused();
        _;
    }

    modifier validateLiquidity(uint16 bps) {
        if (bps > 10_000) revert InvalidLiquidityBps();
        _;
    }

    modifier capNonZero(uint256 cap) {
        if (cap == 0) revert InvalidCap();
        _;
    }

    modifier notFull(uint256 assets) {
        if (totalAssets() + assets > maxTotalAssets) revert FullVault();
        _;
    }

    modifier strategySet() {
        if (strategy == address(0)) revert StrategyNotSet();
        _;
    }


//overrides
    function decimals()
        public
        view
        override(ERC20Upgradeable, ERC4626Upgradeable)
        returns (uint8)
    {
        return ERC4626Upgradeable.decimals();
    }

//main functions
    function initialize(
        address asset_,
        string calldata name_,
        string calldata symbol_,
        address strategy_,
        uint16 liquidityBps_,
        uint256 maxTotalAssets_,
        address owner_
    )
        external
        initializer
        validAddress(asset_)
        validAddress(strategy_)
        validAddress(owner_)
        validateLiquidity(liquidityBps_)
        capNonZero(maxTotalAssets_)
    {
        __ERC20_init(name_, symbol_);
        __ERC4626_init(IERC20(asset_));
        __Ownable_init(owner_);
        __ReentrancyGuard_init();

        liquidityBps = liquidityBps_;
        maxTotalAssets = maxTotalAssets_;

        if (IStrategy(strategy_).asset() != asset_) revert StrategyAssetMismatch();

        strategy = strategy_;

        emit LiquidityBpsSet(liquidityBps_);
        emit MaxTotalAssetsSet(maxTotalAssets_);
        emit StrategySet(address(0), strategy_);
        emit PausedSet(false);
    }

    function setPaused(bool p) external onlyOwner {
        paused = p;
        emit PausedSet(p);
    }

    function setMaxTotalAssets(uint256 cap) external onlyOwner capNonZero(cap) {
        maxTotalAssets = cap;
        emit MaxTotalAssetsSet(cap);
    }

    function setLiquidityBps(uint16 bps) external onlyOwner validateLiquidity(bps) {
        liquidityBps = bps;
        emit LiquidityBpsSet(bps);
    }


    function setStrategy(address newStrategy)
        external
        onlyOwner
        validAddress(newStrategy)
    {
        if (IStrategy(newStrategy).asset() != address(asset())) revert StrategyAssetMismatch();

        address old = strategy;
        strategy = newStrategy;

        emit StrategySet(old, newStrategy);
    }



//overrides
    function totalAssets()
        public
        view
        override
        strategySet
        returns (uint256)
    {
        uint256 local = IERC20(asset()).balanceOf(address(this));
        return local + IStrategy(strategy).totalManagedAssets();
    }

    function pricePerShare() external view returns (uint256) {
        return convertToAssets(1e18);
    }

    function deposit(uint256 assets, address receiver)
        public
        override
        nonReentrant
        notPaused
        notFull(assets)
        returns (uint256 shares)
    {
        shares = super.deposit(assets, receiver);
        _afterDeposit();
    }

    function mint(uint256 shares, address receiver)
        public
        override
        nonReentrant
        notPaused
        notFull(previewMint(shares))
        returns (uint256 assets)
    {
        assets = super.mint(shares, receiver);
        _afterDeposit();
    }

    function withdraw(uint256 assets, address receiver, address owner)
        public
        override
        nonReentrant
        notPaused
        returns (uint256 shares)
    {
        _beforeWithdraw(assets);
        shares = super.withdraw(assets, receiver, owner);
    }

    function redeem(uint256 shares, address receiver, address owner)
        public
        override
        nonReentrant
        notPaused
        returns (uint256 assets)
    {
        uint256 assetsNeeded = previewRedeem(shares);
        _beforeWithdraw(assetsNeeded);
        assets = super.redeem(shares, receiver, owner);
    }


//yield logic
    function _afterDeposit() internal strategySet {
        IERC20 a = IERC20(asset());

        uint256 local = a.balanceOf(address(this));
        uint256 target = (totalAssets() * liquidityBps) / 10_000;

        if (local <= target) return;

        uint256 toAllocate = local - target;

        a.forceApprove(strategy, toAllocate);
        IStrategy(strategy).allocate(toAllocate);
    }

    function _beforeWithdraw(uint256 assetsNeeded) internal strategySet {
        IERC20 a = IERC20(asset());

        uint256 local = a.balanceOf(address(this));
        if (local >= assetsNeeded) return;

        IStrategy(strategy).deallocate(assetsNeeded - local);
    }
}
