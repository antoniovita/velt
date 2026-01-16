// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IStrategyRegistry {

//enum and info    
    enum Status {
        Unverified,
        Approved,
        Deprecated
    }

    struct StrategyInfo {
        bool exists;
        Status status;
        address template;
        address handler;
        address creator;
        address asset;

    //UX
        uint8 riskTier;
        string metadataURI;

        uint64 createdAt;
        uint64 updatedAt;
    }


//events
    event FactorySet(address indexed oldFactory, address indexed newFactory);

    event StrategyRegistered(
        address indexed strategy,
        address indexed template,
        address indexed handler,
        address creator,
        address asset
    );

    event StrategyStatusUpdated(
        address indexed strategy,
        Status oldStatus,
        Status newStatus
    );

    event StrategyMetadataUpdated(
        address indexed strategy,
        string oldURI,
        string newURI
    );

    event StrategyRiskTierUpdated(
        address indexed strategy,
        uint8 oldTier,
        uint8 newTier
    );


//main functions
    function factory() external view returns (address);

    function registerStrategy(
        address strategy,
        address template,
        address handler,
        address creator,
        address asset,
        uint8 riskTier,
        string calldata metadataURI
    ) external;

    function setStatus(address strategy, Status newStatus) external;
    function updateMetadata(address strategy, string calldata newMetadataURI) external;
    function setRiskTier(address strategy, uint8 newRiskTier) external;

    function getInfo(address strategy) external view returns (StrategyInfo memory);
    function getStatus(address strategy) external view returns (Status);
    function isApproved(address strategy) external view returns (bool);

    function totalStrategies() external view returns (uint256);
    function strategyAt(uint256 index) external view returns (address);
}
