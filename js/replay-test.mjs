import "dotenv/config";
import {
    Wallet,
    JsonRpcProvider,
    Contract,
    parseUnits,
    randomBytes,
    hexlify,
    Signature
} from "ethers";

const PROXY = "0x082970551884b4F91414C1A1080DDbe4367A5D42";

const ABI = [
    "function name() view returns (string)",
    "function owner() view returns (address)",
    "function transferWithAuthorization(address,address,uint256,uint256,uint256,bytes32,uint8,bytes32,bytes32)"
];

async function main() {
    const provider = new JsonRpcProvider(process.env.SEPOLIA_RPC_URL);
    const signer = new Wallet(process.env.PRIVATE_KEY);
    const relayer = new Wallet(process.env.RELAYER_PRIVATE_KEY, provider);

    const token = new Contract(PROXY, ABI, provider);

    const domain = {
        name: await token.name(),
        version: "1",
        chainId: 11155111,
        verifyingContract: PROXY
    };

    if ((await token.owner()).toLowerCase() !== signer.address.toLowerCase()) {
        throw new Error("Signer is not the token owner.");
    }

    const validAfter = Math.floor(Date.now() / 1000) - 60;
    const validBefore = validAfter + 3600;
    const nonce = hexlify(randomBytes(32));

    const message = {
        from: signer.address,
        to: relayer.address,
        value: parseUnits("1", 18),
        validAfter,
        validBefore,
        nonce
    };

    const types = {
        TransferWithAuthorization: [
            { name: "from", type: "address" },
            { name: "to", type: "address" },
            { name: "value", type: "uint256" },
            { name: "validAfter", type: "uint256" },
            { name: "validBefore", type: "uint256" },
            { name: "nonce", type: "bytes32" }
        ]
    };

    console.log("Creating fresh authorization...");
    const signature = await signer.signTypedData(domain, types, message);
    const { v, r, s } = Signature.from(signature);

    const connectedToken = new Contract(PROXY, ABI, relayer);

    console.log("\nAttempt 1: Executing authorization...");
    const tx = await connectedToken.transferWithAuthorization(
        message.from, message.to, message.value,
        message.validAfter, message.validBefore,
        message.nonce, v, r, s
    );

    await tx.wait();
    console.log("SUCCESS: First execution confirmed.");

    console.log("\nAttempt 2: Reusing the same authorization...");

    try {
        const replayTx = await connectedToken.transferWithAuthorization(
            message.from, message.to, message.value,
            message.validAfter, message.validBefore,
            message.nonce, v, r, s
        );

        await replayTx.wait();
        console.log("ERROR: Replay unexpectedly succeeded!");
    } catch (error) {
        console.log("SUCCESS: Replay rejected!");
        console.log("Reason:", error.shortMessage || error.message);
    }
}

main().catch((error) => {
    console.error("ERROR:", error.shortMessage || error.message);
    process.exitCode = 1;
});
