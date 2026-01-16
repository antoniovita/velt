# Velt - Tokenized Yield Vault Infrastructure

This README documents the entire project codebase, file by file, explaining the role of each contract, function, state, and main flow. The repository is a Hardhat project that implements the on-chain infrastructure for ERC-4626 vaults with factories, registries, and template-based curated strategies.

## Overview of what exists in the repo

- `contracts/` contains all Solidity contracts of the protocol.
- `contracts/interfaces/` contains the public interfaces used by contracts.
- `contracts/templates/` contains clonable strategy templates.
- `contracts/factory/` contains factories to create strategies and vaults (EIP-1167 clones).
- `contracts/registry/` contains registries for discovery and curation.
- `contracts/handlers/` contains handlers that build `initData` for templates.
- `hardhat.config.ts` configures compiler and networks.
- `scripts/` contains helper scripts.
- `ignition/` and `test/` contain example files (Counter), not related to the Velt contracts.

## How to run locally (hardhat)

1) Install dependencies

```bash
npm install
```

2) Compile

```bash
npx hardhat compile
```

3) Tests

```bash
npx hardhat test
```

Note: the current tests are for the `Counter` example and there is no `Counter` contract in `contracts/`, so these tests should not pass without adjustments.

## Hardhat configuration (`hardhat.config.ts`)

- Plugin: `@nomicfoundation/hardhat-toolbox-mocha-ethers` for tests and ethers integration.
- Solidity:
  - `version: 0.8.28`.
  - `profiles.production` enables optimizer (runs 200) for production builds.
- Networks:
  - `hardhatMainnet` and `hardhatOp` are simulated networks (EDR) for L1 and OP.
  - `sepolia` uses `configVariable("SEPOLIA_RPC_URL")` and `configVariable("SEPOLIA_PRIVATE_KEY")`.

## Contracts and interfaces (detailed explanation)

### `contracts/Modifiers.sol`

Reusable errors and modifiers used in several contracts.

- `error ZeroAddress()` fires when a zero address is passed.
- `error BadTier()` fires when the risk tier is invalid.

Modifiers:
- `validAddress(address a)`: revert if `a == address(0)`.
- `invalidTier(uint8 riskTier)`: revert if `riskTier == 0` or `riskTier > 5`.
  - Implicit rule: valid risk tier is 1..5.

### `contracts/interfaces/IStrategy.sol`

Standard strategy interface.

Errors:
- `NotVault()`: vault-only functions.
- `NotInitialized()`: strategy not initialized yet.
- `AlreadyInitialized()`: repeated initialization.
- `InvalidAddress()`: invalid address in params.
- `AssetMismatch()`: asset does not match expected.

Events:
- `Initialized(asset, vault)`: emitted on initialization.
- `Allocated(assets)`: emitted when assets are sent to external protocol.
- `Deallocated(assets)`: emitted when assets return to the vault.

Functions:
- `initialize(asset_, vault_, initData)`: configures the strategy with asset, vault, and external data.
- `allocate(assets)`: allocates assets to generate yield.
- `deallocate(assets)`: redeems assets from yield.
- `totalManagedAssets()`: total under management in the strategy.
- `asset()` and `vault()`: basic getters.

### `contracts/interfaces/IStrategyRegistry.sol`

Strategy registry with curation and metadata.

- `Status`: `Unverified`, `Approved`, `Deprecated`.
- `StrategyInfo` stores existence, status, template, handler, creator, asset, riskTier, metadata, and timestamps.

Main events:
- `FactorySet` defines the allowed factory.
- `StrategyRegistered` and update events.

Main functions:
- `registerStrategy(...)`: called only by the factory.
- `setStatus`, `updateMetadata`, `setRiskTier`: owner administration.
- `getInfo`, `getStatus`, `isApproved`: queries.
- `totalStrategies`, `strategyAt`: enumeration.

### `contracts/interfaces/IVaultRegistry.sol`

Vault registry.

- `VaultType`: `Official` or `Community`.
- `Status`: `Unlisted`, `Listed`, `Blocked`.
- `VaultInfo` stores existence, type, status, asset, strategy, creator, owner, riskTier, metadata, and timestamps.

Functions:
- `registerVault(...)`: called only by the factory.
- `setStatus`, `updateMetadata`, `setRiskTier`: owner administration.
- `getInfo`, `getStatus`: queries.
- `totalVaults`, `vaultAt`: enumeration.

### `contracts/interfaces/ITemplateHandler.sol`

Template handler interface.

- `buildInitData(asset, params)`: builds the `initData` to pass into `IStrategy.initialize`.
- `handlerId()`: stable handler identifier (useful for frontend).

### `contracts/interfaces/IHandlerRegistry.sol`

Handler registry.

- `Status`: `Inactive`, `Approved`, `Deprecated`.
- `HandlerInfo`: handler data (status, id, timestamps).

Functions:
- `registerHandler(handler)`: registers handler and captures `handlerId()`.
- `setHandlerStatus(handler, newStatus)`.
- `getStatus`, `getHandlerId`, `getInfo`, `exists`.
- `totalHandlers`, `handlerAt`.

### `contracts/interfaces/IAavePool.sol`

Minimal interface for Aave Pool.

- `supply(asset, amount, onBehalfOf, referralCode)`.
- `withdraw(asset, amount, to)`.

### `contracts/interfaces/IAToken.sol`

Minimal interface for Aave aToken.

- `balanceOf(user)` returns the aToken balance.

### `contracts/interfaces/IAaveProtocolDataProvider.sol`

Minimal interface for the Aave DataProvider.

- `getReserveTokensAddresses(asset)` returns aToken, stableDebt, and variableDebt addresses.

### `contracts/Velt.sol` (Vault ERC-4626)

Clonable vault that implements ERC-4626 and integrates with a strategy.

State:
- `strategy`: address of the active strategy.
- `maxTotalAssets`: cap on total assets.
- `paused`: pauses operations.
- `liquidityBps`: percentage of total kept liquid in the vault (0-10_000).

Events:
- `PausedSet`, `MaxTotalAssetsSet`, `LiquidityBpsSet`, `StrategySet`.

Modifiers:
- `notPaused()`: revert if `paused`.
- `validateLiquidity(bps)`: `bps <= 10_000`.
- `capNonZero(cap)`: `cap != 0`.
- `notFull(assets)`: `totalAssets() + assets <= maxTotalAssets`.
- `strategySet()`: strategy must exist.

Main functions:
- `initialize(asset, name, symbol, strategy, liquidityBps, maxTotalAssets, owner)`
  - Initializes ERC20 + ERC4626 + Ownable + ReentrancyGuard.
  - Validates asset/strategy/owner.
  - Validates `liquidityBps` and `maxTotalAssets`.
  - Checks `IStrategy(strategy).asset()` to ensure strategy and asset match.
  - Saves params and emits events.

- Administration (owner-only):
  - `setPaused(bool)`.
  - `setMaxTotalAssets(uint256)`.
  - `setLiquidityBps(uint16)`.
  - `setStrategy(address)` validates that the strategy asset matches the vault asset.

- Overrides:
  - `decimals()`: uses the ERC4626 decimals.
  - `totalAssets()`: sums local vault balance with `IStrategy.totalManagedAssets()`.

- Overridden ERC-4626 functions:
  - `deposit(assets, receiver)` and `mint(shares, receiver)`:
    - Check `notPaused` and `notFull`.
    - Execute base ERC-4626 flow.
    - Call `_afterDeposit()`.
  - `withdraw(assets, receiver, owner)` and `redeem(shares, receiver, owner)`:
    - Check `notPaused`.
    - Call `_beforeWithdraw(assetsNeeded)` before withdrawal.

- Yield logic:
  - `_afterDeposit()`:
    - Computes `local` (vault balance) and `target = totalAssets * liquidityBps / 10_000`.
    - If `local > target`, approves and allocates the difference to the strategy.
  - `_beforeWithdraw(assetsNeeded)`:
    - If local balance is sufficient, do nothing.
    - Otherwise, call `strategy.deallocate` to bring liquidity back.

- `pricePerShare()` returns `convertToAssets(1e18)` for share price queries.

### `contracts/templates/StrategyAaveConservative.sol`

Strategy template to allocate assets to Aave conservatively.

State:
- `initialized`: controls one-time initialization.
- `asset`: address of the managed token.
- `vault`: address of the authorized vault.
- `pool`: `IAavePool`.
- `aToken`: `IAToken` to measure total managed.

Modifiers:
- `onlyVault()`: only the vault can call allocate/deallocate.
- `isInitialized()`: requires `initialized == true`.
- `alreadyInitialized()`: revert if already initialized.

Functions:
- `initialize(asset, vault, initData)`:
  - `initData` contains `(pool, aToken)`.
  - Validates addresses and marks `initialized`.
  - Sets asset, vault, pool, and aToken.
  - Calls `aToken.balanceOf(address(this))` as a sanity check.
  - Emits `Initialized`.

- `allocate(assets)`:
  - Does nothing if `assets == 0`.
  - Approves and calls `pool.supply`.
  - Emits `Allocated`.

- `deallocate(assets)`:
  - Does nothing if `assets == 0`.
  - Calls `pool.withdraw` and sends to the vault.
  - Emits `Deallocated`.

- `totalManagedAssets()`:
  - Returns `aToken.balanceOf(address(this))`.

### `contracts/handlers/AaveConservativeHandler.sol`

Handler that creates `initData` for the Aave template.

State:
- `aavePoolAllowed`: allowlist of pools.
- `aaveDataProviderAllowed`: allowlist of data providers.

Events:
- `AavePoolAllowedSet` and `AaveDataProviderAllowedSet`.

Functions:
- `handlerId()`: returns `keccak256("AAVE_CONSERVATIVE_HANDLER")`.
- `setAavePoolAllowed(pool, allowed)` and `setAaveDataProviderAllowed(provider, allowed)`:
  - Owner-only, validates address.

- `buildInitData(asset, params)`:
  - `params` contains `(aavePool, dataProvider)`.
  - Validates addresses and allowlists.
  - Uses `IAaveProtocolDataProvider` to get `aToken`.
  - Reverts if the asset is not supported.
  - Returns `abi.encode(aavePool, aToken)` for the strategy.

### `contracts/factory/StrategyFactory.sol`

Factory that creates strategy clones from templates.

State:
- `strategyRegistry`: strategy registry.
- `handlerRegistry`: handler registry.
- `templateConfig`: map `template -> {allowed, handler}`.

Events:
- `StrategyRegistrySet`, `HandlerRegistrySet`, `TemplateConfigured`.
- `StrategyCreated`.

Functions:
- `setStrategyRegistry(newRegistry)` and `setHandlerRegistry(newRegistry)`:
  - Owner-only.
- `configureTemplate(template, handler, allowed)`:
  - Defines which handler validates the template and whether the template is allowlisted.

- `createStrategy(template, asset, vault, params, riskTier, metadataURI)`:
  - Validates addresses and loads `TemplateConfig`.
  - Reverts if template is not allowed or handler is missing.
  - Requires `handlerRegistry` set and handler approved.
  - Calls `handler.buildInitData(asset, params)`.
  - Creates clone of template (`EIP-1167`).
  - Initializes the strategy with `asset`, `vault`, `initData`.
  - Registers in `StrategyRegistry` (initial status `Unverified`).
  - Emits `StrategyCreated`.

### `contracts/factory/VaultFactory.sol`

Factory that creates Velt vault clones.

State:
- `veltTemplate`: vault implementation cloned.
- `vaultRegistry`: vault registry.
- `strategyRegistry`: strategy registry (for curation).
- `protocolOwner`: default owner of official vaults.

Events:
- `VeltTemplateSet`, `VaultRegistrySet`, `StrategyRegistrySet`, `ProtocolOwnerSet`.
- `VaultCreated`.

Modifiers:
- `validateCreateParams(liquidityBps, cap)`: validates bps and cap.
- `requireStrategyApproved(strategy)`: requires Approved status.
- `requireStrategyApprovedOrUnverified(strategy)`: allows Approved or Unverified.

Functions:
- `setVeltTemplate`, `setVaultRegistry`, `setStrategyRegistry`, `setProtocolOwner`:
  - Owner-only.

- `createOfficialVault(...)`:
  - Requires Approved strategy.
  - Clones `veltTemplate`.
  - Initializes the vault with `protocolOwner` as owner.
  - Registers in `VaultRegistry` as `Official`.
  - Emits `VaultCreated`.

- `createCommunityVault(...)`:
  - Allows Approved or Unverified strategy.
  - Clones `veltTemplate`.
  - Initializes the vault with `msg.sender` as owner.
  - Registers in `VaultRegistry` as `Community`.
  - Emits `VaultCreated`.

### `contracts/registry/StrategyRegistry.sol`

Strategy registry, owner-controlled, written only by the factory.

State:
- `factory`: authorized address to register.
- `strategies`: map `strategy -> StrategyInfo`.
- `strategyList`: list for enumeration.

Functions:
- `setFactory(newFactory)`:
  - Owner-only.
- `registerStrategy(...)`:
  - Factory-only.
  - Validates addresses and riskTier (1..5).
  - Initial status `Unverified`.
- `setStatus`, `updateMetadata`, `setRiskTier`:
  - Owner-only.
- `getInfo`, `getStatus`, `isApproved`, `totalStrategies`, `strategyAt`.

### `contracts/registry/VaultRegistry.sol`

Vault registry, owner-controlled, written only by the factory.

State:
- `factory`: authorized address to register.
- `vaults`: map `vault -> VaultInfo`.
- `vaultList`: list for enumeration.

Functions:
- `setFactory(newFactory)`:
  - Owner-only.
- `registerVault(...)`:
  - Factory-only.
  - Validates addresses and riskTier (1..5).
  - Initial status `Unlisted`.
- `setStatus`, `updateMetadata`, `setRiskTier`:
  - Owner-only.
- `getInfo`, `getStatus`, `totalVaults`, `vaultAt`.

### `contracts/registry/HandlerRegistry.sol`

Registry of handlers that build initData for templates.

State:
- `handlers`: map `handler -> HandlerInfo`.
- `handlerList`: list for enumeration.

Functions:
- `registerHandler(handler)`:
  - Owner-only.
  - Reads `handlerId()` from the handler.
  - Saves with initial status `Inactive`.
- `setHandlerStatus(handler, newStatus)`:
  - Owner-only.
- `getStatus`, `getHandlerId`, `getInfo`, `exists`.
- `totalHandlers`, `handlerAt`.

## Scripts and examples

### `scripts/send-op-tx.ts`

Example script that connects to the `hardhatOp` network and sends a simple transaction (1 wei) from the signer to itself. Used to validate connectivity and OP chainType support.

### `ignition/modules/Counter.ts` and `test/Counter.ts`

Hardhat example files (Counter). The `Counter` contract does not exist in `contracts/`, so:
- `npx hardhat test` should fail if these tests are executed.
- If you want to use them, add a `Counter.sol` contract or remove/update the tests.

## Full flow (end-to-end)

Below is the full protocol flow, from initial setup to deposits and withdrawals.

### 1) Bootstrap and curation (admin)

1. Deploy base contracts:
   - `HandlerRegistry`, `StrategyRegistry`, `VaultRegistry`.
   - Templates: `StrategyAaveConservative` and `Velt` (implementations).
   - Factories: `StrategyFactory` and `VaultFactory`.
   - Handlers: `AaveConservativeHandler`.

2. Configure registries/factories:
   - `StrategyRegistry.setFactory(StrategyFactory)`.
   - `VaultRegistry.setFactory(VaultFactory)`.
   - `StrategyFactory.setHandlerRegistry(HandlerRegistry)`.

3. Register and approve the handler:
   - `HandlerRegistry.registerHandler(AaveConservativeHandler)`.
   - `HandlerRegistry.setHandlerStatus(handler, Approved)`.

4. Configure template:
   - `StrategyFactory.configureTemplate(template, handler, true)`.

### 2) Strategy creation (user)

Flow:

```
User
  -> StrategyFactory.createStrategy(template, asset, vault, params, riskTier, metadata)
    -> validate template/handler
    -> handler.buildInitData(asset, params)
    -> clone template (EIP-1167)
    -> strategy.initialize(asset, vault, initData)
    -> StrategyRegistry.registerStrategy(..., status = Unverified)
    -> emit StrategyCreated
```

Notes:
- `params` is interpreted by the handler (Aave: pool + dataProvider).
- `riskTier` must be 1..5.

### 3) Vault creation (user)

Official flow:

```
User
  -> VaultFactory.createOfficialVault(...)
    -> require strategy Approved
    -> clone Velt
    -> Velt.initialize(..., owner = protocolOwner)
    -> VaultRegistry.registerVault(..., type = Official)
    -> emit VaultCreated
```

Community flow:

```
User
  -> VaultFactory.createCommunityVault(...)
    -> strategy Approved or Unverified
    -> clone Velt
    -> Velt.initialize(..., owner = msg.sender)
    -> VaultRegistry.registerVault(..., type = Community)
    -> emit VaultCreated
```

### 4) Deposits and withdrawals (end users)

Deposit/mint flow:

```
User
  -> Velt.deposit / Velt.mint
    -> ERC4626 deposits and mints shares
    -> _afterDeposit:
         compute target = totalAssets * liquidityBps / 10_000
         if local balance > target:
           allocate excess via strategy.allocate
```

Withdraw/redeem flow:

```
User
  -> Velt.withdraw / Velt.redeem
    -> _beforeWithdraw:
         if local balance < assetsNeeded:
           strategy.deallocate(assetsNeeded - local)
    -> ERC4626 burns shares and transfers assets
```

## Important rules and invariants

- `riskTier` is always between 1 and 5.
- `liquidityBps` is always between 0 and 10_000.
- `maxTotalAssets` is never zero.
- Strategy must have `asset` equal to the vault asset.
- Strategies can only be created via `StrategyFactory` (template + handler curation).
- Registries only register via factory.
