// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Clones} from "@openzeppelin/contracts/proxy/Clones.sol";

import {IVaultRegistry} from "../interfaces/IVaultRegistry.sol";
import {IStrategyRegistry} from "../interfaces/IStrategyRegistry.sol";
import {Velt} from "../Velt.sol";

import {Modifiers} from "../Modifiers.sol";

//errors
error InvalidLiquidityBps();
error InvalidCap();
error StrategyNotAllowed();
error ImplementationNotSet();

contract VaultFactory is Ownable, Modifiers {
    using Clones for address;

//template used
    address public veltTemplate;

//registries
    IVaultRegistry public vaultRegistry;
    IStrategyRegistry public strategyRegistry;

//standard owner for official vaults
    address public protocolOwner;

//events
    event VeltTemplateSet(address indexed oldTemplate, address indexed newTemplate);

    event VaultRegistrySet(address indexed oldRegistry, address indexed newRegistry);
    event StrategyRegistrySet(address indexed oldRegistry, address indexed newRegistry);

    event ProtocolOwnerSet(address indexed oldOwner, address indexed newOwner);

    event VaultCreated(
        address indexed vault,
        IVaultRegistry.VaultType vaultType,
        address indexed asset,
        address indexed strategy,
        address creator,
        address owner
    );

    constructor(
        address owner_,
        address veltTemplate_,
        address vaultRegistry_,
        address strategyRegistry_,
        address protocolOwner_
    )
        Ownable(owner_)
        validAddress(veltTemplate_)
        validAddress(vaultRegistry_)
        validAddress(strategyRegistry_)
        validAddress(protocolOwner_)
    {
        veltTemplate = veltTemplate_;
        vaultRegistry = IVaultRegistry(vaultRegistry_);
        strategyRegistry = IStrategyRegistry(strategyRegistry_);
        protocolOwner = protocolOwner_;
    }

//modifiers
    modifier validateCreateParams(uint16 liquidityBps, uint256 cap) {
        if (liquidityBps > 10_000) revert InvalidLiquidityBps();
        if (cap == 0) revert InvalidCap();
        _;
    }

    modifier requireStrategyApproved(address s) {
        if (strategyRegistry.getStatus(s) != IStrategyRegistry.Status.Approved) {
            revert StrategyNotAllowed();
        }
        _;
    }

    modifier requireStrategyApprovedOrUnverified(address s) {
        IStrategyRegistry.Status st = strategyRegistry.getStatus(s);
        if (st != IStrategyRegistry.Status.Approved && st != IStrategyRegistry.Status.Unverified) {
            revert StrategyNotAllowed();
        }
        _;
    }


//main functions
    function setVeltTemplate(address newTemplate)
        external
        onlyOwner
        validAddress(newTemplate)
    {
        address old = veltTemplate;
        veltTemplate = newTemplate;
        emit VeltTemplateSet(old, newTemplate);
    }

    function setVaultRegistry(address newRegistry)
        external
        onlyOwner
        validAddress(newRegistry)
    {
        address old = address(vaultRegistry);
        vaultRegistry = IVaultRegistry(newRegistry);
        emit VaultRegistrySet(old, newRegistry);
    }

    function setStrategyRegistry(address newRegistry)
        external
        onlyOwner
        validAddress(newRegistry)
    {
        address old = address(strategyRegistry);
        strategyRegistry = IStrategyRegistry(newRegistry);
        emit StrategyRegistrySet(old, newRegistry);
    }

    function setProtocolOwner(address newProtocolOwner)
        external
        onlyOwner
        validAddress(newProtocolOwner)
    {
        address old = protocolOwner;
        protocolOwner = newProtocolOwner;
        emit ProtocolOwnerSet(old, newProtocolOwner);
    }

    function createOfficialVault(
        address asset,
        address strategy,
        string calldata name,
        string calldata symbol,
        uint16 liquidityBps,
        uint256 maxTotalAssets,
        uint8 riskTier,
        string calldata metadataURI
    )
        external

        validateCreateParams(liquidityBps, maxTotalAssets)
        requireStrategyApproved(strategy)

        returns (address vault)
    {

        address impl = veltTemplate;
        if (impl == address(0)) revert ImplementationNotSet();

        vault = impl.clone();

        Velt(vault).initialize(
            asset,
            name,
            symbol,
            strategy,
            liquidityBps,
            maxTotalAssets,
            protocolOwner
        );

        vaultRegistry.registerVault(
            vault,
            IVaultRegistry.VaultType.Official,
            asset,
            strategy,
            msg.sender,
            protocolOwner,
            riskTier,
            metadataURI
        );

        emit VaultCreated(vault, IVaultRegistry.VaultType.Official, asset, strategy, msg.sender, protocolOwner);
    }


    function createCommunityVault(
        address asset,
        address strategy,
        string calldata name,
        string calldata symbol,
        uint16 liquidityBps,
        uint256 maxTotalAssets,
        uint8 riskTier,
        string calldata metadataURI
    )
        external

        validateCreateParams(liquidityBps, maxTotalAssets)
        requireStrategyApprovedOrUnverified(strategy)
        
        returns (address vault)
    {

        address impl = veltTemplate;
        if (impl == address(0)) revert ImplementationNotSet();

        vault = impl.clone();

        Velt(vault).initialize(
            asset,
            name,
            symbol,
            strategy,
            liquidityBps,
            maxTotalAssets,
            msg.sender
        );

        vaultRegistry.registerVault(
            vault,
            IVaultRegistry.VaultType.Community,
            asset,
            strategy,
            msg.sender,
            msg.sender,
            riskTier,
            metadataURI
        );

        emit VaultCreated(vault, IVaultRegistry.VaultType.Community, asset, strategy, msg.sender, msg.sender);
    }
}
