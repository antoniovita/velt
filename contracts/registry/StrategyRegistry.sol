// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IStrategyRegistry} from "../interfaces/IStrategyRegistry.sol";
import {Modifiers} from "../Modifiers.sol";

//errors
error NotFactory();
error StrategyAlreadyRegistered();
error StrategyNotRegistered();
error InvalidRiskTier();

contract StrategyRegistry is IStrategyRegistry, Ownable, Modifiers {
    
    address public override factory;

    mapping(address => StrategyInfo) private strategies;
    address[] private strategyList;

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

    function registerStrategy(
        address strategy,
        address template,
        address handler,
        address creator,
        address asset,
        uint8 riskTier,
        string calldata metadataURI
    )
        external
        onlyFactory
        validAddress(strategy)
        validAddress(template)
        validAddress(handler)
        validAddress(creator)
        validAddress(asset)
        invalidTier(riskTier)
    {
        if (strategies[strategy].exists) revert StrategyAlreadyRegistered();

        strategies[strategy] = StrategyInfo({
            exists: true,
            status: Status.Unverified,

            template: template,
            handler: handler,
            creator: creator,
            asset: asset,

            riskTier: riskTier,
            metadataURI: metadataURI,

            createdAt: uint64(block.timestamp),
            updatedAt: uint64(block.timestamp)
        });

        strategyList.push(strategy);

        emit StrategyRegistered(strategy, template, handler, creator, asset);
    }

    function setStatus(address strategy, Status newStatus)
        external
        onlyOwner
        validAddress(strategy)
    {
        StrategyInfo storage info = strategies[strategy];
        if (!info.exists) revert StrategyNotRegistered();

        Status old = info.status;
        info.status = newStatus;
        info.updatedAt = uint64(block.timestamp);

        emit StrategyStatusUpdated(strategy, old, newStatus);
    }

    function updateMetadata(address strategy, string calldata newMetadataURI)
        external
        onlyOwner
        validAddress(strategy)
    {
        StrategyInfo storage info = strategies[strategy];
        if (!info.exists) revert StrategyNotRegistered();

        string memory old = info.metadataURI;
        info.metadataURI = newMetadataURI;
        info.updatedAt = uint64(block.timestamp);

        emit StrategyMetadataUpdated(strategy, old, newMetadataURI);
    }

    function setRiskTier(address strategy, uint8 newRiskTier)
        external
        onlyOwner
        validAddress(strategy)
        invalidTier(newRiskTier)
    {
        StrategyInfo storage info = strategies[strategy];
        if (!info.exists) revert StrategyNotRegistered();

        uint8 old = info.riskTier;
        info.riskTier = newRiskTier;
        info.updatedAt = uint64(block.timestamp);

        emit StrategyRiskTierUpdated(strategy, old, newRiskTier);
    }

    function getInfo(address strategy) external view returns (StrategyInfo memory) {
        return strategies[strategy];
    }

    function getStatus(address strategy) external view returns (Status) {
        return strategies[strategy].status;
    }

    function isApproved(address strategy) external view returns (bool) {
        return strategies[strategy].status == Status.Approved;
    }

    function totalStrategies() external view returns (uint256) {
        return strategyList.length;
    }

    function strategyAt(uint256 index) external view returns (address) {
        return strategyList[index];
    }
}
