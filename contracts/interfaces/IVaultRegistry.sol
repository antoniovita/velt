// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IVaultRegistry {

//enums
    enum VaultType { Official, Community }
    enum Status { Unlisted, Listed, Blocked }

    struct VaultInfo {
        bool exists;
        VaultType vaultType;
        Status status;
        address asset;
        address strategy;
        address creator;
        address owner;

    //UX
        uint8 riskTier;
        string metadataURI;

        uint64 createdAt;
        uint64 updatedAt;
    }


//events
    event FactorySet(address indexed oldFactory, address indexed newFactory);

    event VaultRegistered(
        address indexed vault,
        VaultType vaultType,
        address indexed asset,
        address indexed strategy,
        address creator,
        address owner
    );

    event VaultStatusUpdated(address indexed vault, Status oldStatus, Status newStatus);
    event VaultMetadataUpdated(address indexed vault, string oldURI, string newURI);
    event VaultRiskTierUpdated(address indexed vault, uint8 oldTier, uint8 newTier);


//main functions
    function factory() external view returns (address);

    function registerVault(
        address vault,
        VaultType vaultType,
        address asset,
        address strategy,
        address creator,
        address owner,
        uint8 riskTier,
        string calldata metadataURI
    ) external;

    function setStatus(address vault, Status newStatus) external;
    function updateMetadata(address vault, string calldata newMetadataURI) external;
    function setRiskTier(address vault, uint8 newRiskTier) external;

    function getInfo(address vault) external view returns (VaultInfo memory);
    function getStatus(address vault) external view returns (Status);

    function totalVaults() external view returns (uint256);
    function vaultAt(uint256 index) external view returns (address);
}
