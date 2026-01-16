// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IVaultRegistry} from "../interfaces/IVaultRegistry.sol";
import {Modifiers} from "../Modifiers.sol";

//errors
error NotFactory();
error VaultAlreadyRegistered();
error VaultNotRegistered();
error InvalidRiskTier();

contract VaultRegistry is IVaultRegistry, Ownable, Modifiers {
    address public override factory;

    mapping(address => VaultInfo) private vaults;
    address[] private vaultList;

//modifiers
    modifier onlyFactory() {
        if (msg.sender != factory) revert NotFactory();
        _;
    }

    constructor(address owner_, address factory_)
        Ownable(owner_)
        validAddress(factory_)
    {
        factory = factory_;
        emit FactorySet(address(0), factory_);
    }

//main functions
    function setFactory(address newFactory)
        external
        onlyOwner
        validAddress(newFactory)
    {
        address old = factory;
        factory = newFactory;
        emit FactorySet(old, newFactory);
    }



    function registerVault(
        address vault,
        VaultType vaultType,
        address asset,
        address strategy,
        address creator,
        address owner,
        uint8 riskTier,
        string calldata metadataURI
    )
        external
        onlyFactory
        validAddress(vault)
        validAddress(asset)
        validAddress(strategy)
        validAddress(creator)
        validAddress(owner)
        invalidTier(riskTier)
    {
        if (vaults[vault].exists) revert VaultAlreadyRegistered();

        vaults[vault] = VaultInfo({
            exists: true,

            vaultType: vaultType,
            status: Status.Unlisted,

            asset: asset,
            strategy: strategy,

            creator: creator,
            owner: owner,

            riskTier: riskTier,
            metadataURI: metadataURI,

            createdAt: uint64(block.timestamp),
            updatedAt: uint64(block.timestamp)
        });

        vaultList.push(vault);

        emit VaultRegistered(vault, vaultType, asset, strategy, creator, owner);
    }

    function setStatus(address vault, Status newStatus)
        external
        onlyOwner
        validAddress(vault)
    {
        VaultInfo storage info = vaults[vault];
        if (!info.exists) revert VaultNotRegistered();

        Status old = info.status;
        info.status = newStatus;
        info.updatedAt = uint64(block.timestamp);

        emit VaultStatusUpdated(vault, old, newStatus);
    }

    function updateMetadata(address vault, string calldata newMetadataURI)
        external
        onlyOwner
        validAddress(vault)
    {
        VaultInfo storage info = vaults[vault];
        if (!info.exists) revert VaultNotRegistered();

        string memory old = info.metadataURI;
        info.metadataURI = newMetadataURI;
        info.updatedAt = uint64(block.timestamp);

        emit VaultMetadataUpdated(vault, old, newMetadataURI);
    }

    function setRiskTier(address vault, uint8 newRiskTier)
        external
        onlyOwner
        validAddress(vault)
        invalidTier(newRiskTier)
    {
        VaultInfo storage info = vaults[vault];
        if (!info.exists) revert VaultNotRegistered();

        uint8 old = info.riskTier;
        info.riskTier = newRiskTier;
        info.updatedAt = uint64(block.timestamp);

        emit VaultRiskTierUpdated(vault, old, newRiskTier);
    }

    function getInfo(address vault) external view returns (VaultInfo memory) {
        return vaults[vault];
    }

    function getStatus(address vault) external view returns (Status) {
        return vaults[vault].status;
    }

    function totalVaults() external view returns (uint256) {
        return vaultList.length;
    }

    function vaultAt(uint256 index) external view returns (address) {
        return vaultList[index];
    }
}
