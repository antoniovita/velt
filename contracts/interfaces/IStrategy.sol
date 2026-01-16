// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IStrategy {

//errors
    error NotVault();
    error NotInitialized();
    error AlreadyInitialized();
    error InvalidAddress();
    error AssetMismatch();

//events
    event Initialized(address indexed asset, address indexed vault);
    event Allocated(uint256 assets);
    event Deallocated(uint256 assets);

    function initialize( address asset_, address vault_, bytes calldata initData) external;

    function allocate(uint256 assets) external;

    function deallocate(uint256 assets) external;

    function totalManagedAssets() external view returns (uint256);

    function asset() external view returns (address);

    function vault() external view returns (address);
}
