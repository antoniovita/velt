// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

import {IAaveProtocolDataProvider} from "../interfaces/IAaveProtocolDataProvider.sol";
import {ITemplateHandler} from "../interfaces/ITemplateHandler.sol";

import {Modifiers} from "../Modifiers.sol";

//errors
    error PoolNotAllowed();
    error DataProviderNotAllowed();
    error UnsupportedAssetOnAave();
    error InvalidAddress();

contract AaveConservativeHandler is ITemplateHandler, Ownable, Modifiers {

//allowlists
    mapping(address => bool) public aavePoolAllowed;
    mapping(address => bool) public aaveDataProviderAllowed;

//events
    event AavePoolAllowedSet(address indexed pool, bool allowed);
    event AaveDataProviderAllowedSet(address indexed dataProvider, bool allowed);

    constructor(address owner_) Ownable(owner_) {}


//identification for frontend params
    function handlerId() external pure returns (bytes32) {
        return keccak256("AAVE_CONSERVATIVE_HANDLER");
    }

//admin
    function setAavePoolAllowed(address pool, bool allowed)
        external
        onlyOwner
        validAddress(pool)
    {
        aavePoolAllowed[pool] = allowed;
        emit AavePoolAllowedSet(pool, allowed);
    }

    function setAaveDataProviderAllowed(address dataProvider, bool allowed)
        external
        onlyOwner
        validAddress(dataProvider)
    {
        aaveDataProviderAllowed[dataProvider] = allowed;
        emit AaveDataProviderAllowedSet(dataProvider, allowed);
    }


//init data
    function buildInitData(address asset, bytes calldata params)
        external
        view
        validAddress(asset)
        returns (bytes memory initData)
    {
        (address aavePool, address dataProvider) = abi.decode(params, (address, address));

        if (aavePool == address(0) || dataProvider == address(0)) revert InvalidAddress();

        if (!aavePoolAllowed[aavePool]) revert PoolNotAllowed();
        if (!aaveDataProviderAllowed[dataProvider]) revert DataProviderNotAllowed();

        (address aToken,,) = IAaveProtocolDataProvider(dataProvider).getReserveTokensAddresses(asset);

        if (aToken == address(0)) revert UnsupportedAssetOnAave();

        initData = abi.encode(aavePool, aToken);
    }
}
