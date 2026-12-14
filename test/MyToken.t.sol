// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {MyTokenV1} from "../src/MyTokenV1.sol";
import {MyTokenV2} from "../src/MyTokenV2.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract MyTokenTest is Test {
    MyTokenV1 public token;

    uint256 internal ownerPrivateKey = 0xA11CE;
    uint256 internal alicePrivateKey = 0xB0B;
    uint256 internal relayerPrivateKey = 0xCAFE;

    address internal owner;
    address internal alice;
    address internal bob;
    address internal relayer;

    function setUp() public {
        owner = vm.addr(ownerPrivateKey);
        alice = vm.addr(alicePrivateKey);
        bob = makeAddr("bob");
        relayer = vm.addr(relayerPrivateKey);

        MyTokenV1 implementation = new MyTokenV1();

        bytes memory initData = abi.encodeCall(
            MyTokenV1.initialize,
            ("MyToken", "MTK", 1_000_000 ether, owner)
        );

        ERC1967Proxy proxy = new ERC1967Proxy(
            address(implementation),
            initData
        );

        token = MyTokenV1(address(proxy));
    }

    function testInitialization() public view {
        assertEq(token.name(), "MyToken");
        assertEq(token.symbol(), "MTK");
        assertEq(token.totalSupply(), 1_000_000 ether);
        assertEq(token.balanceOf(owner), 1_000_000 ether);
        assertEq(token.owner(), owner);
    }

    function testTransferWithAuthorization() public {
        uint256 value = 100 ether;
        uint256 validAfter = block.timestamp - 1;
        uint256 validBefore = block.timestamp + 1 days;
        bytes32 nonce = keccak256("transfer-1");

        bytes32 typeHash = keccak256(
            "TransferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
        );

        bytes32 structHash = keccak256(
            abi.encode(
                typeHash,
                owner,
                bob,
                value,
                validAfter,
                validBefore,
                nonce
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        vm.prank(relayer);
        token.transferWithAuthorization(
            owner,
            bob,
            value,
            validAfter,
            validBefore,
            nonce,
            v,
            r,
            s
        );

        assertEq(token.balanceOf(bob), value);
        assertTrue(token.authorizationState(owner, nonce));
    }

    function testReceiveWithAuthorization() public {
        uint256 value = 50 ether;
        uint256 validAfter = block.timestamp - 1;
        uint256 validBefore = block.timestamp + 1 days;
        bytes32 nonce = keccak256("receive-1");

        bytes32 typeHash = keccak256(
            "ReceiveWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
        );

        bytes32 structHash = keccak256(
            abi.encode(
                typeHash,
                owner,
                bob,
                value,
                validAfter,
                validBefore,
                nonce
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        vm.prank(bob);
        token.receiveWithAuthorization(
            owner,
            bob,
            value,
            validAfter,
            validBefore,
            nonce,
            v,
            r,
            s
        );

        assertEq(token.balanceOf(bob), value);
        assertTrue(token.authorizationState(owner, nonce));
    }

    function testCannotReuseAuthorization() public {
        uint256 value = 10 ether;
        uint256 validAfter = block.timestamp - 1;
        uint256 validBefore = block.timestamp + 1 days;
        bytes32 nonce = keccak256("replay-test");

        bytes32 typeHash = keccak256(
            "TransferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
        );

        bytes32 structHash = keccak256(
            abi.encode(
                typeHash,
                owner,
                bob,
                value,
                validAfter,
                validBefore,
                nonce
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        token.transferWithAuthorization(
            owner,
            bob,
            value,
            validAfter,
            validBefore,
            nonce,
            v,
            r,
            s
        );

        vm.expectRevert("Authorization already used");

        token.transferWithAuthorization(
            owner,
            bob,
            value,
            validAfter,
            validBefore,
            nonce,
            v,
            r,
            s
        );
    }

    function testOnlyOwnerCanUpgrade() public {
        MyTokenV2 newImplementation = new MyTokenV2();

        vm.prank(alice);
        vm.expectRevert();
        token.upgradeToAndCall(address(newImplementation), bytes(""));
    }

    function testOwnerCanUpgradeAndPreserveStorage() public {
        uint256 ownerBalanceBefore = token.balanceOf(owner);
        uint256 supplyBefore = token.totalSupply();

        MyTokenV2 newImplementation = new MyTokenV2();

        vm.prank(owner);
        token.upgradeToAndCall(address(newImplementation), bytes(""));

        MyTokenV2 upgradedToken = MyTokenV2(address(token));

        assertEq(upgradedToken.version(), "V2");
        assertEq(upgradedToken.balanceOf(owner), ownerBalanceBefore);
        assertEq(upgradedToken.totalSupply(), supplyBefore);
    }
}
