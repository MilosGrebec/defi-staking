# G Stake

G Stake is a Solidity staking demo on Ethereum Sepolia. Users deposit a test ERC-20 token, earn a share of a funded rewards campaign, and can withdraw their stake and claim accrued rewards independently.

This repository contains the smart contracts, Foundry tests, and deployment scripts. The dashboard lives in the [G Stake frontend repository](https://github.com/MilosGrebec/defi-staking-web).

## Contracts

| Contract | Responsibility |
| --- | --- |
| [StakingPool](src/StakingPool.sol) | Holds staking deposits, tracks each wallet's balance, and distributes a separate ERC-20 reward token. |
| [DemoToken](src/DemoToken.sol) | Fixed-supply ERC-20 implementation deployed twice as `STAKE` and `RWD`. |
| [StakeFaucet](src/StakeFaucet.sol) | Transfers 100 `STAKE` from its funded balance. Each address can claim once per faucet deployment. |

### Staking flow

1. Call `StakeFaucet.claim()` to receive 100 `STAKE`.
2. On the `STAKE` token, call `approve(pool, amount)`, then call `StakingPool.stake(amount)`.
3. Read the current deposit with `stakedBalance(account)` and claimable rewards with `earned(account)`.
4. Call `withdraw(amount)` to recover part or all of the deposit. Call `claimReward()` separately to receive accrued `RWD`.

### Reward accounting

The deployer is the immutable reward administrator. It approves the reward token and calls `startRewards(rate, duration)` to fund the full campaign upfront. The rate is denominated in the smallest units of `RWD` per second, and the initial budget is `rate × duration`.

The pool uses a cumulative reward-per-staked-token value and a checkpoint for each account. Before a deposit, withdrawal, or claim, it settles the account against the existing checkpoint. Changes in stake therefore affect rewards from that point forward, and updating one account requires no loop over other stakers.

Rewards accrue only while the campaign is active and the pool has a nonzero balance of recorded stakes. If the pool is empty, that interval does not earn rewards for the next depositor. Each pool supports one campaign. Accrued rewards can still be claimed and principal can still be withdrawn after the campaign ends. Undistributed rewards and rounding dust stay in the pool.

## Sepolia smoke-test deployment

| Contract | Address |
| --- | --- |
| `STAKE` token | [`0x3761C833deeC54a157d284c3a3399808bCCe603F`](https://sepolia.etherscan.io/address/0x3761C833deeC54a157d284c3a3399808bCCe603F) |
| `RWD` token | [`0xBF36ca57c093D31Be15c73EE68550CB68bCa5Db0`](https://sepolia.etherscan.io/address/0xBF36ca57c093D31Be15c73EE68550CB68bCa5Db0) |
| Staking pool | [`0xb61e3B0B0566aebd5ECF677069b8af812Bd40394`](https://sepolia.etherscan.io/address/0xb61e3B0B0566aebd5ECF677069b8af812Bd40394) |
| Faucet | [`0x93610Fa3021FAAeC739AF2D909186f09f4Dc94E6`](https://sepolia.etherscan.io/address/0x93610Fa3021FAAeC739AF2D909186f09f4Dc94E6) |

The smoke test used a 24-hour campaign at 0.01 `RWD` per second, funded with 864 `RWD` and a faucet seeded with 100,000 `STAKE`. To run a fresh campaign, deploy a new pool using the steps below.

## Development

Install [Foundry](https://getfoundry.sh/) and clone the repository with its pinned Git submodules:

```bash
git clone --recurse-submodules https://github.com/MilosGrebec/defi-staking.git
cd defi-staking
forge build
forge test
```

If you already cloned the repository, run `git submodule update --init --recursive` first. The tests cover deposit and withdrawal accounting, reward distribution as stake balances change, empty-pool intervals, failed campaign funding, and the faucet's one-claim limit.

### Deploy to Anvil

Start `anvil` in a separate terminal. From the repository root, run the deployment script using Anvil's default first account:

```bash
forge script script/DeployLocal.s.sol:DeployLocal \
  --rpc-url http://127.0.0.1:8545 \
  --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 \
  --unlocked --broadcast
```

### Deploy to Sepolia

Use a funded Sepolia wallet and import it into a local Foundry keystore:

```bash
cast wallet import staking-sepolia --interactive
```

Set `SEPOLIA_RPC_URL` and `SEPOLIA_DEPLOYER` to your Sepolia RPC endpoint and the public address of that keystore. Then run:

```bash
forge script script/DeploySepolia.s.sol:DeploySepolia \
  --rpc-url "$SEPOLIA_RPC_URL" \
  --account staking-sepolia \
  --sender "$SEPOLIA_DEPLOYER" \
  --broadcast --slow
```

The Sepolia script checks the chain ID before deployment. It defaults to a 24-hour campaign. Set `CAMPAIGN_DURATION_SECONDS` before running the script to use a different duration.

The scripts print the `STAKE`, `RWD`, pool, and faucet addresses. For the frontend, set `VITE_NETWORK=sepolia` and enter the pool, stake token, and faucet addresses as `VITE_POOL_ADDRESS`, `VITE_STAKE_TOKEN_ADDRESS`, and `VITE_FAUCET_ADDRESS`. The dashboard reads the reward token address from the pool.
