// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MyTokenV1} from "./MyTokenV1.sol";

contract MyTokenV2 is MyTokenV1 {

    function version() external pure returns (string memory) {
        return "V2";
    }

    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }
}
