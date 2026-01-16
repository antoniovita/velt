// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IAToken {
    function balanceOf(address user) external view returns (uint256);
}