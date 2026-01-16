// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IHandlerRegistry} from "../interfaces/IHandlerRegistry.sol";
import {ITemplateHandler} from "../interfaces/ITemplateHandler.sol";
import {Modifiers} from "../Modifiers.sol";

error HandlerAlreadyRegistered();
error HandlerNotRegistered();

contract HandlerRegistry is IHandlerRegistry, Ownable, Modifiers {

//handlers list
    mapping(address => HandlerInfo) private handlers;
    address[] private handlerList;

    constructor(address owner_) Ownable(owner_) {}


//main functions
    function registerHandler(address handler)
        external
        onlyOwner
        validAddress(handler)
    {
        if (handlers[handler].exists) revert HandlerAlreadyRegistered();

        bytes32 id = ITemplateHandler(handler).handlerId();

        handlers[handler] = HandlerInfo({
            exists: true,
            status: Status.Inactive,
            handlerId: id,
            createdAt: uint64(block.timestamp),
            updatedAt: uint64(block.timestamp)
        });

        handlerList.push(handler);

        emit HandlerRegistered(handler, id);
    }

    function setHandlerStatus(address handler, Status newStatus)
        external
        onlyOwner
        validAddress(handler)
    {
        HandlerInfo storage info = handlers[handler];
        if (!info.exists) revert HandlerNotRegistered();

        Status old = info.status;
        info.status = newStatus;
        info.updatedAt = uint64(block.timestamp);

        emit HandlerStatusUpdated(handler, old, newStatus);
    }

    function getStatus(address handler) external view returns (Status) {
        return handlers[handler].status;
    }

    function getHandlerId(address handler) external view returns (bytes32) {
        return handlers[handler].handlerId;
    }

    function getInfo(address handler) external view returns (HandlerInfo memory) {
        return handlers[handler];
    }

    function exists(address handler) external view returns (bool) {
        return handlers[handler].exists;
    }

    function totalHandlers() external view returns (uint256) {
        return handlerList.length;
    }

    function handlerAt(uint256 index) external view returns (address) {
        return handlerList[index];
    }
}
