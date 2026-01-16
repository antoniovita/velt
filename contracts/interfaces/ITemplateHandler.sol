// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface ITemplateHandler {
    function buildInitData(address asset, bytes calldata params) external view returns (bytes memory initData);

    /// @notice (Opcional) Uma assinatura/ID do handler (útil pra debug)
    function handlerId() external pure returns (bytes32);
}
