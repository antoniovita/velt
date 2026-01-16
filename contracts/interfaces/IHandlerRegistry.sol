// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IHandlerRegistry {
    enum Status {
        Inactive,
        Approved,
        Deprecated
    }

    struct HandlerInfo {
        bool exists;
        Status status;
        bytes32 handlerId;
        uint64 createdAt;
        uint64 updatedAt;
    }

    event HandlerRegistered(address indexed handler, bytes32 indexed handlerId);
    event HandlerStatusUpdated(address indexed handler, Status oldStatus, Status newStatus);

    function registerHandler(address handler) external;
    function setHandlerStatus(address handler, Status newStatus) external;

    function getStatus(address handler) external view returns (Status);
    function getHandlerId(address handler) external view returns (bytes32);
    function getInfo(address handler) external view returns (HandlerInfo memory);

    function totalHandlers() external view returns (uint256);
    function handlerAt(uint256 index) external view returns (address);
    function exists(address handler) external view returns (bool);
}
