// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

error ZeroAddress();
error BadTier();

abstract contract Modifiers {
    modifier validAddress(address a) {
        if (a == address(0)) revert ZeroAddress();
        _;
    }

    modifier invalidTier(uint8 riskTier) {
        if (riskTier == 0 || riskTier > 5) revert BadTier();
        _;
    }
}
