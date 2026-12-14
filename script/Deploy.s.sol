// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {MyTokenV1} from "../src/MyTokenV1.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract Deploy is Script {

    function run()
        external
        returns (address proxyAddress, address implementationAddress)
    {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");

        string memory tokenName = vm.envOr("TOKEN_NAME", string("MyToken"));
        string memory tokenSymbol = vm.envOr("TOKEN_SYMBOL", string("MTK"));
        uint256 initialSupply = vm.envOr("INITIAL_SUPPLY", uint256(1000000));

        address deployer = vm.addr(deployerKey);

        vm.startBroadcast(deployerKey);

        // Deploy V1 implementation
        MyTokenV1 implementation = new MyTokenV1();

        // Encode initialize() call
        bytes memory initData = abi.encodeCall(
            MyTokenV1.initialize,
            (
                tokenName,
                tokenSymbol,
                initialSupply * 10 ** 18,
                deployer
            )
        );

        // Deploy proxy and initialize it
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(implementation),
            initData
        );

        vm.stopBroadcast();

        return (
            address(proxy),
            address(implementation)
        );
    }
}
