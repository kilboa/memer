// Auto-generated chain-specific contracts for chain 8453
// This file contains only contracts deployed on chain 8453

export type ContractName = string;
export interface DeployedContract {
    address: string;
    abi: any[];
    chainId?: number;
}

// Static ABI imports
import AerodromeLiquiditySetupABI from './abi/8453/AerodromeLiquiditySetupABI.json';
import IAerodromePoolABI from './abi/8453/IAerodromePoolABI.json';
import IUniswapV3PoolABI from './abi/8453/IUniswapV3PoolABI.json';
import LPTokenLockerABI from './abi/8453/LPTokenLockerABI.json';
import MemerControllerABI from './abi/8453/MemerControllerABI.json';
import MemerCoreABI from './abi/8453/MemerCoreABI.json';
import MemerFeaturesABI from './abi/8453/MemerFeaturesABI.json';
import MemerUSDTierManagerABI from './abi/8453/MemerUSDTierManagerABI.json';
import MemerVestingABI from './abi/8453/MemerVestingABI.json';
import MultiSigFactoryABI from './abi/8453/MultiSigFactoryABI.json';
import MultiSigTimelockControllerABI from './abi/8453/MultiSigTimelockControllerABI.json';
import MultiSigWalletABI from './abi/8453/MultiSigWalletABI.json';
import UniswapLiquiditySetupABI from './abi/8453/UniswapLiquiditySetupABI.json';

// ERC20 ABI for WETH balance queries
const ERC20_ABI = [
    {
        constant: true,
        inputs: [{ name: '_owner', type: 'address' }],
        name: 'balanceOf',
        outputs: [{ name: 'balance', type: 'uint256' }],
        type: 'function',
    },
];

// Contract definitions
const deployedContracts8453: Record<string, DeployedContract> = {
    multiSigFactory: { address: '0xa76074907cf35174a1cd8abec0d9ab09e6d99ddd', abi: MultiSigFactoryABI.abi, chainId: 8453 },
    timelockController: { address: '0x446ebac226291d559c5640bc2e1e7cdd4bc60ca0', abi: MultiSigTimelockControllerABI.abi, chainId: 8453 },
    memerCore: { address: '0xf66f158dafcdb37e7f3a3d76151ed076941c17db', abi: MemerCoreABI.abi, chainId: 8453 },
    memerVesting: { address: '0x3dc714d8a7b292347572527ecbe299cb22f1f170', abi: MemerVestingABI.abi, chainId: 8453 },
    deploymentMultiSig: { address: '0xe4b736026f2bf980149db8f97750f1ff69fa2c14', abi: MultiSigWalletABI.abi, chainId: 8453 },
    treasuryMultiSig: { address: '0x462728854850e98af35580146d0c8f271adf3972', abi: MultiSigWalletABI.abi, chainId: 8453 },
    founderMultiSig: { address: '0x49cf9581e8eaf859cf92b2168baf515f6eec5574', abi: MultiSigWalletABI.abi, chainId: 8453 },
    earlyContributorMultiSig: { address: '0x04a58696730ab620150a7aceda86e5114a24a1fe', abi: MultiSigWalletABI.abi, chainId: 8453 },
    charityMultiSig: { address: '0xf3c0b2c232e1ff05f72719c16c6aa59dd925d78b', abi: MultiSigWalletABI.abi, chainId: 8453 },
    marketingMultiSig: { address: '0x3907df3f1276a8015a4836efdaf13a6c12f5e460', abi: MultiSigWalletABI.abi, chainId: 8453 },
    communityRewardsMultiSig: { address: '0x7576c75c93b19fcd53e6bb039de64bb0728564af', abi: MultiSigWalletABI.abi, chainId: 8453 },
    memerController: { address: '0x9603ddfd24fd948e426e5eb79b75483f37767da5', abi: MemerControllerABI.abi, chainId: 8453 },
    memerFeatures: { address: '0x8beaed05bf69f001c1ca03146baa5d0745b0f292', abi: MemerFeaturesABI.abi, chainId: 8453 },
    memerUSDTierManager: { address: '0x1b2520e65340034bb477ffb51882798e5506710b', abi: MemerUSDTierManagerABI.abi, chainId: 8453 },
    uniswapSetup: { address: '0x245dc370719de741c057034085c520b67fa2fbe4', abi: UniswapLiquiditySetupABI.abi, chainId: 8453 },
    aerodromeSetup: { address: '0x6b5733465a8a99000f3d598d4def2d45348de14c', abi: AerodromeLiquiditySetupABI.abi, chainId: 8453 },
    lpTokenLocker: { address: '0xe34216bb07173605d1f7a4bdc5ddf638704b22a0', abi: LPTokenLockerABI.abi, chainId: 8453 },
    uniswapLowFeePool: { address: '0xAeec9C9A8d5859fF453a18Ed7B851ef9Db512A73', abi: IUniswapV3PoolABI.abi, chainId: 8453 },
    uniswapHighFeePool: { address: '0xc8DeE29F3de3f4b0bC9F9dA8C6cc0f02e028cAD2', abi: IUniswapV3PoolABI.abi, chainId: 8453 },
    aerodromePool: { address: '0xE87E34F27aA4AA66f07ddFEA60044779Db7Ca9A0', abi: IAerodromePoolABI.abi, chainId: 8453 },
    // DEX addresses
    wethAddress: { address: '0x4200000000000000000000000000000000000006', abi: ERC20_ABI, chainId: 8453 },
    uniswapV3Factory: { address: '0x33128a8fc17869897dce68ed026d694621f6fdfd', abi: ERC20_ABI, chainId: 8453 },
    uniswapPositionManager: { address: '0x03a520b32c04bf3beef7beb72e919cf822ed34f1', abi: ERC20_ABI, chainId: 8453 },
    uniswapSwapRouter: { address: '0x2626664c2603336e57b271c5c0b26f421741e481', abi: ERC20_ABI, chainId: 8453 },
    uniswapQuoter: { address: '0x3d4e44eb1374240ce5f1b871ab261cd16335b76a', abi: ERC20_ABI, chainId: 8453 },
    aerodromeRouter: { address: '0x6cb442acf35158d5eda88fe602221b67b400be3e', abi: ERC20_ABI, chainId: 8453 },
    aerodromeFactory: { address: '0x420dd381b31aef6683db6b902084cb0ffece40da', abi: ERC20_ABI, chainId: 8453 },
    chainlinkEthUsdPriceFeed: { address: '0x71041dddad3595f9ced3dccfbe3d1f4b0a16bb70', abi: ERC20_ABI, chainId: 8453 },
};

export default deployedContracts8453;
