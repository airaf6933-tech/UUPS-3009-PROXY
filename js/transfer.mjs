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
    "function balanceOf(address) view returns (uint256)",
    "function transferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce,uint8 v,bytes32 r,bytes32 s)"
];

async function main() {
    if (!process.env.PRIVATE_KEY || !process.env.RELAYER_PRIVATE_KEY || !process.env.SEPOLIA_RPC_URL) {
        throw new Error("Missing PRIVATE_KEY, RELAYER_PRIVATE_KEY, or SEPOLIA_RPC_URL in .env");
    }

    const provider = new JsonRpcProvider(process.env.SEPOLIA_RPC_URL);

    const signer = new Wallet(process.env.PRIVATE_KEY);
    const relayer = new Wallet(process.env.RELAYER_PRIVATE_KEY, provider);

    const token = new Contract(PROXY, ABI, provider);

    const network = await provider.getNetwork();
    if (network.chainId !== 11155111n) {
        throw new Error("Wrong network. Expected Sepolia.");
    }

    const tokenOwner = await token.owner();

    if (signer.address.toLowerCase() !== tokenOwner.toLowerCase()) {
        throw new Error("PRIVATE_KEY does not belong to the token owner.");
    }

    const tokenName = await token.name();
    const recipient = relayer.address;
    const value = parseUnits("1", 18);

    const validAfter = Math.floor(Date.now() / 1000) - 60;
    const validBefore = validAfter + 3600;
    const nonce = hexlify(randomBytes(32));

    const domain = {
        name: tokenName,
        version: "1",
        chainId: 11155111,
        verifyingContract: PROXY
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

    const message = {
        from: signer.address,
        to: recipient,
        value,
        validAfter,
        validBefore,
        nonce
    };

    console.log("Token:", tokenName);
    console.log("Signer:", signer.address);
    console.log("Relayer / Recipient:", recipient);
    console.log("Amount: 1 MTK");
    console.log("\nSigning authorization OFF-CHAIN...");

    const signature = await signer.signTypedData(
        domain,
        types,
        message
    );

    const { v, r, s } = Signature.from(signature);

    console.log("Signature created successfully!");
    console.log("\nSubmitting transaction through relayer...");

    const tokenWithRelayer = new Contract(PROXY, ABI, relayer);

    const tx = await tokenWithRelayer.transferWithAuthorization(
        message.from,
        message.to,
        message.value,
        message.validAfter,
        message.validBefore,
        message.nonce,
        v,
        r,
        s
    );

    console.log("Transaction hash:", tx.hash);

    const receipt = await tx.wait();

    console.log("Transaction confirmed in block:", receipt.blockNumber);

    const balance = await token.balanceOf(recipient);

    console.log("Relayer's MTK balance:", balance.toString());
    console.log("SUCCESS: Off-chain authorization was executed!");
}

main().catch((error) => {
    console.error("ERROR:", error.shortMessage || error.message);
    process.exitCode = 1;
});
