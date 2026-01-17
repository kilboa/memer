// Auto-generated chain-specific contracts for chain 31337
// This file contains only contracts deployed on chain 31337

export type ContractName = string;
export interface DeployedContract {
    address: string;
    abi: any[];
    chainId?: number;
}

// Static ABI imports
import AerodromeLiquiditySetupABI from './abi/31337/AerodromeLiquiditySetupABI.json';
import IAerodromePoolABI from './abi/31337/IAerodromePoolABI.json';
import IUniswapV3PoolABI from './abi/31337/IUniswapV3PoolABI.json';
import LPTokenLockerABI from './abi/31337/LPTokenLockerABI.json';
import MemerControllerABI from './abi/31337/MemerControllerABI.json';
import MemerCoreABI from './abi/31337/MemerCoreABI.json';
import MemerFeaturesABI from './abi/31337/MemerFeaturesABI.json';
import MemerUSDTierManagerABI from './abi/31337/MemerUSDTierManagerABI.json';
import MemerVestingABI from './abi/31337/MemerVestingABI.json';
import MultiSigFactoryABI from './abi/31337/MultiSigFactoryABI.json';
import MultiSigTimelockControllerABI from './abi/31337/MultiSigTimelockControllerABI.json';
import MultiSigWalletABI from './abi/31337/MultiSigWalletABI.json';
import UniswapLiquiditySetupABI from './abi/31337/UniswapLiquiditySetupABI.json';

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
const deployedContracts31337: Record<string, DeployedContract> = {
    multiSigFactory: { address: '0x1fcd16fb97e2957fb85bf556bd4f6b56bb81bcaa', abi: MultiSigFactoryABI.abi, chainId: 31337 },
    timelockController: { address: '0x22092f60d796a0773cd6acb8a14afd248d6afd34', abi: MultiSigTimelockControllerABI.abi, chainId: 31337 },
    memerCore: { address: '0x7781bf0a3898a8f04350a2018cb9e15e8c3b7cd1', abi: MemerCoreABI.abi, chainId: 31337 },
    memerVesting: { address: '0x5c7C3B6D7D1a2FF1E99A20Bc5E934d0991e81990', abi: MemerVestingABI.abi, chainId: 31337 },
    deploymentMultiSig: { address: '0x4f60724d7be4e4038ad59817a7ef83a6c4060577', abi: MultiSigWalletABI.abi, chainId: 31337 },
    treasuryMultiSig: { address: '0xb85ff12da67639ddb40d7fb55fdb7b63fa88ab6a', abi: MultiSigWalletABI.abi, chainId: 31337 },
    founderMultiSig: { address: '0x6fe430e54cc5634871a02ddca2a039d7415e83dc', abi: MultiSigWalletABI.abi, chainId: 31337 },
    earlyContributorMultiSig: { address: '0xd60fca04de429735a5f9731629544a5b6374c179', abi: MultiSigWalletABI.abi, chainId: 31337 },
    charityMultiSig: { address: '0x09776569f925a736b80cc4721ef1617e0c491b4f', abi: MultiSigWalletABI.abi, chainId: 31337 },
    marketingMultiSig: { address: '0xa9c32dfcf63fe728f1e38fb30ea31813c811ab3b', abi: MultiSigWalletABI.abi, chainId: 31337 },
    communityRewardsMultiSig: { address: '0xa54de36c1dee224453a2a340440d5f8cea3ab99f', abi: MultiSigWalletABI.abi, chainId: 31337 },
    memerController: { address: '0x7eb0b294a350176476333a962f2b22fae82c3d85', abi: MemerControllerABI.abi, chainId: 31337 },
    memerFeatures: { address: '0x9096d0c055424bc44e0fc7d85f9bcbf3e8b1e407', abi: MemerFeaturesABI.abi, chainId: 31337 },
    memerUSDTierManager: { address: '0x9b9d2b9482ef09c965ded3d07cdef3c016d01921', abi: MemerUSDTierManagerABI.abi, chainId: 31337 },
    uniswapSetup: { address: '0xd5c94db409a0d086ec593c947830328dfdecd2e7', abi: UniswapLiquiditySetupABI.abi, chainId: 31337 },
    aerodromeSetup: { address: '0x6cc995a85a9af66ca08cce41b07cd9223d1e66c0', abi: AerodromeLiquiditySetupABI.abi, chainId: 31337 },
    lpTokenLocker: { address: '0x2d500913b2a526a0b7cb0f32d85d629b8ec02ec5', abi: LPTokenLockerABI.abi, chainId: 31337 },
    uniswapLowFeePool: { address: '0x11ae0c27a365233Ce65895156fBC4Bbb2bDa8e5D', abi: IUniswapV3PoolABI.abi, chainId: 31337 },
    uniswapHighFeePool: { address: '0x60fE062D90CC8c999202249f0d6f1a8728583dcB', abi: IUniswapV3PoolABI.abi, chainId: 31337 },
    aerodromePool: { address: '0x9C8d552AE1b8BAa8Dd98a9d60753812cCd1769D8', abi: IAerodromePoolABI.abi, chainId: 31337 },
    // DEX addresses
    wethAddress: { address: '0x4200000000000000000000000000000000000006', abi: ERC20_ABI, chainId: 31337 },
    uniswapV3Factory: { address: '0x33128a8fc17869897dce68ed026d694621f6fdfd', abi: ERC20_ABI, chainId: 31337 },
    uniswapPositionManager: { address: '0x03a520b32c04bf3beef7beb72e919cf822ed34f1', abi: ERC20_ABI, chainId: 31337 },
    uniswapSwapRouter: { address: '0x2626664c2603336e57b271c5c0b26f421741e481', abi: ERC20_ABI, chainId: 31337 },
    uniswapQuoter: { address: '0x3d4e44eb1374240ce5f1b871ab261cd16335b76a', abi: ERC20_ABI, chainId: 31337 },
    aerodromeRouter: { address: '0x6cb442acf35158d5eda88fe602221b67b400be3e', abi: ERC20_ABI, chainId: 31337 },
    aerodromeFactory: { address: '0x420dd381b31aef6683db6b902084cb0ffece40da', abi: ERC20_ABI, chainId: 31337 },
    chainlinkEthUsdPriceFeed: { address: '0x71041dddad3595f9ced3dccfbe3d1f4b0a16bb70', abi: ERC20_ABI, chainId: 31337 },
};

export default deployedContracts31337;
