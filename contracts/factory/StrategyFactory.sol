// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Clones} from "@openzeppelin/contracts/proxy/Clones.sol";

import {IStrategy} from "../interfaces/IStrategy.sol";
import {IStrategyRegistry} from "../interfaces/IStrategyRegistry.sol";
import {ITemplateHandler} from "../interfaces/ITemplateHandler.sol";
import {IHandlerRegistry} from "../interfaces/IHandlerRegistry.sol";
import {Modifiers} from "../Modifiers.sol";

//errors
error TemplateNotAllowed();
error HandlerNotSet();
error HandlerNotApproved();
error HandlerRegistryNotSet();

contract StrategyFactory is Ownable, Modifiers {
    using Clones for address;

    IHandlerRegistry public handlerRegistry;

    struct TemplateConfig {
        bool allowed;
        address handler;
    }

    IStrategyRegistry public strategyRegistry;

    mapping(address => TemplateConfig) public templateConfig;

//events
    event StrategyRegistrySet(address indexed oldRegistry, address indexed newRegistry);
    event HandlerRegistrySet(address indexed oldRegistry, address indexed newRegistry);
    event TemplateConfigured(address indexed template, address indexed handler, bool allowed);

    event StrategyCreated(
        address indexed strategy,
        address indexed template,
        address indexed handler,
        address creator,
        address asset,
        address vault
    );

    constructor(address owner_, address strategyRegistry_)
        Ownable(owner_)
        validAddress(strategyRegistry_)
    {
        strategyRegistry = IStrategyRegistry(strategyRegistry_);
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

    function setHandlerRegistry(address newRegistry)
        external
        onlyOwner
        validAddress(newRegistry)
    {
        address old = address(handlerRegistry);
        handlerRegistry = IHandlerRegistry(newRegistry);
        emit HandlerRegistrySet(old, newRegistry);
    }

    function configureTemplate(address template, address handler, bool allowed)
        external
        onlyOwner
        validAddress(template)
        validAddress(handler)
    {
        templateConfig[template] = TemplateConfig({allowed: allowed, handler: handler});
        emit TemplateConfigured(template, handler, allowed);
    }


    function createStrategy(
        address template,
        address asset,
        address vault,
        bytes calldata params,
        uint8 riskTier,
        string calldata metadataURI
    )
        external
        validAddress(template)
        validAddress(asset)
        validAddress(vault)
        returns (address strategy)
    {
        TemplateConfig memory cfg = templateConfig[template];

        if (!cfg.allowed) revert TemplateNotAllowed();
        if (cfg.handler == address(0)) revert HandlerNotSet();

        if (address(handlerRegistry) == address(0)) revert HandlerRegistryNotSet();

        if (handlerRegistry.getStatus(cfg.handler) != IHandlerRegistry.Status.Approved) {
            revert HandlerNotApproved();
        }

        bytes memory initData = ITemplateHandler(cfg.handler).buildInitData(asset, params);

        strategy = template.clone();

        IStrategy(strategy).initialize(asset, vault, initData);

        strategyRegistry.registerStrategy(
            strategy,
            template,
            cfg.handler,
            msg.sender,
            asset,
            riskTier,
            metadataURI
        );

        emit StrategyCreated(strategy, template, cfg.handler, msg.sender, asset, vault);
    }
}
