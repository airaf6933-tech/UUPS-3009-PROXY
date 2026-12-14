// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {MyTokenV2} from "../src/MyTokenV2.sol";
import {MyTokenV1} from "../src/MyTokenV1.sol";

contract Upgrade is Script {

    function run() external returns (address newImplementationAddress) {
        uint256 ownerKey = vm.envUint("PRIVATE_KEY");
        address proxyAddress = vm.envAddress("PROXY_ADDRESS");

        vm.startBroadcast(ownerKey);

        // Deploy new V2 implementation
        MyTokenV2 newImplementation = new MyTokenV2();

        // Connect to the existing proxy
        MyTokenV1 proxy = MyTokenV1(payable(proxyAddress));

        // Upgrade proxy to V2
        proxy.upgradeToAndCall(
            address(newImplementation),
            bytes("")
        );

        vm.stopBroadcast();

        return address(newImplementation);
    }
}
