# Velt — Documentacao do codigo e fluxo completo

Este README documenta o codigo do projeto inteiro, arquivo por arquivo, explicando o papel de cada contrato, funcao, estado e fluxo principal. O repositorio e um projeto Hardhat que implementa a infraestrutura on-chain para vaults ERC-4626 com factories, registries e strategies baseadas em templates curados.

## Visao geral do que existe no repo

- `contracts/` contem todos os contratos Solidity do protocolo.
- `contracts/interfaces/` guarda as interfaces publicas usadas pelos contratos.
- `contracts/templates/` guarda templates de strategy clonaveis.
- `contracts/factory/` guarda as factories para criar strategies e vaults (EIP-1167 clones).
- `contracts/registry/` guarda registries para discovery e curadoria.
- `contracts/handlers/` guarda handlers que constroem `initData` de templates.
- `hardhat.config.ts` configura compiler e redes.
- `scripts/` contem scripts auxiliares.
- `ignition/` e `test/` contem arquivos de exemplo (Counter), nao relacionados aos contratos do Velt.

## Como rodar localmente (hardhat)

1) Instalar dependencias

```bash
npm install
```

2) Compilar

```bash
npx hardhat compile
```

3) Testes

```bash
npx hardhat test
```

Observacao: os testes atuais sao do exemplo `Counter` e nao ha contrato `Counter` em `contracts/`, entao esses testes nao devem passar sem ajustes.

## Configuracao Hardhat (`hardhat.config.ts`)

- Plugin: `@nomicfoundation/hardhat-toolbox-mocha-ethers` para testes e integracao com ethers.
- Solidity:
  - `version: 0.8.28`.
  - `profiles.production` habilita optimizer (runs 200) para builds de producao.
- Networks:
  - `hardhatMainnet` e `hardhatOp` sao redes simuladas (EDR) para L1 e OP.
  - `sepolia` usa `configVariable("SEPOLIA_RPC_URL")` e `configVariable("SEPOLIA_PRIVATE_KEY")`.

## Contratos e interfaces (explicacao detalhada)

### `contracts/Modifiers.sol`

Erros e modificadores reutilizados em varios contratos.

- `error ZeroAddress()` dispara quando um endereco zero e passado.
- `error BadTier()` dispara quando o risk tier e invalido.

Modificadores:
- `validAddress(address a)`: revert se `a == address(0)`.
- `invalidTier(uint8 riskTier)`: revert se `riskTier == 0` ou `riskTier > 5`.
  - Regra implicita: risk tier valido e 1..5.

### `contracts/interfaces/IStrategy.sol`

Interface padrao de strategies.

Erros:
- `NotVault()`: funcoes exclusivas do vault.
- `NotInitialized()`: strategy ainda nao inicializada.
- `AlreadyInitialized()`: inicializacao repetida.
- `InvalidAddress()`: endereco invalido nos params.
- `AssetMismatch()`: asset nao bate com o esperado.

Eventos:
- `Initialized(asset, vault)`: emitido na inicializacao.
- `Allocated(assets)`: emitido quando assets vao para o protocolo externo.
- `Deallocated(assets)`: emitido quando assets voltam para o vault.

Funcoes:
- `initialize(asset_, vault_, initData)`: configura a strategy com asset, vault e dados externos.
- `allocate(assets)`: aloca assets para gerar yield.
- `deallocate(assets)`: resgata assets do yield.
- `totalManagedAssets()`: total sob gestao na strategy.
- `asset()` e `vault()`: getters basicos.

### `contracts/interfaces/IStrategyRegistry.sol`

Registry de strategies com curadoria e metadata.

- `Status`: `Unverified`, `Approved`, `Deprecated`.
- `StrategyInfo` guarda existencia, status, template, handler, criador, asset, riskTier, metadata e timestamps.

Eventos principais:
- `FactorySet` define a factory permitida.
- `StrategyRegistered` e eventos de update.

Funcoes principais:
- `registerStrategy(...)`: chamado apenas pela factory.
- `setStatus`, `updateMetadata`, `setRiskTier`: administracao do owner.
- `getInfo`, `getStatus`, `isApproved`: consultas.
- `totalStrategies`, `strategyAt`: enumeracao.

### `contracts/interfaces/IVaultRegistry.sol`

Registry de vaults.

- `VaultType`: `Official` ou `Community`.
- `Status`: `Unlisted`, `Listed`, `Blocked`.
- `VaultInfo` guarda existencia, tipo, status, asset, strategy, creator, owner, riskTier, metadata e timestamps.

Funcoes:
- `registerVault(...)`: chamado apenas pela factory.
- `setStatus`, `updateMetadata`, `setRiskTier`: administracao do owner.
- `getInfo`, `getStatus`: consultas.
- `totalVaults`, `vaultAt`: enumeracao.

### `contracts/interfaces/ITemplateHandler.sol`

Interface para handlers de templates.

- `buildInitData(asset, params)`: constroi o `initData` a ser passado para `IStrategy.initialize`.
- `handlerId()`: identificador estavel do handler (util para frontend).

### `contracts/interfaces/IHandlerRegistry.sol`

Registry de handlers.

- `Status`: `Inactive`, `Approved`, `Deprecated`.
- `HandlerInfo`: dados do handler (status, id, timestamps).

Funcoes:
- `registerHandler(handler)`: registra handler e captura `handlerId()`.
- `setHandlerStatus(handler, newStatus)`.
- `getStatus`, `getHandlerId`, `getInfo`, `exists`.
- `totalHandlers`, `handlerAt`.

### `contracts/interfaces/IAavePool.sol`

Interface minima para Aave Pool.

- `supply(asset, amount, onBehalfOf, referralCode)`.
- `withdraw(asset, amount, to)`.

### `contracts/interfaces/IAToken.sol`

Interface minima do aToken da Aave.

- `balanceOf(user)` retorna saldo do aToken.

### `contracts/interfaces/IAaveProtocolDataProvider.sol`

Interface minima do DataProvider da Aave.

- `getReserveTokensAddresses(asset)` retorna addresses de aToken, stableDebt e variableDebt.

### `contracts/Velt.sol` (Vault ERC-4626)

Vault clonavel que implementa ERC-4626 e integra com uma strategy.

Estado:
- `strategy`: endereco da strategy ativa.
- `maxTotalAssets`: cap do total de assets.
- `paused`: pausa operacoes.
- `liquidityBps`: porcentagem do total mantida liquida no vault (0-10_000).

Eventos:
- `PausedSet`, `MaxTotalAssetsSet`, `LiquidityBpsSet`, `StrategySet`.

Modificadores:
- `notPaused()`: revert se `paused`.
- `validateLiquidity(bps)`: `bps <= 10_000`.
- `capNonZero(cap)`: `cap != 0`.
- `notFull(assets)`: `totalAssets() + assets <= maxTotalAssets`.
- `strategySet()`: strategy precisa existir.

Funcoes principais:
- `initialize(asset, name, symbol, strategy, liquidityBps, maxTotalAssets, owner)`
  - Inicializa ERC20 + ERC4626 + Ownable + ReentrancyGuard.
  - Valida asset/strategy/owner.
  - Valida `liquidityBps` e `maxTotalAssets`.
  - Checa `IStrategy(strategy).asset()` para garantir que strategy e asset batem.
  - Salva parametros e emite eventos.

- Administracao (apenas owner):
  - `setPaused(bool)`.
  - `setMaxTotalAssets(uint256)`.
  - `setLiquidityBps(uint16)`.
  - `setStrategy(address)` valida que o asset da strategy bate com o asset do vault.

- Overrides:
  - `decimals()`: usa o decimals do ERC4626.
  - `totalAssets()`: soma saldo local do vault com `IStrategy.totalManagedAssets()`.

- Funcoes ERC-4626 sobrescritas:
  - `deposit(assets, receiver)` e `mint(shares, receiver)`:
    - Verificam `notPaused` e `notFull`.
    - Executam o fluxo ERC-4626 base.
    - Chamam `_afterDeposit()`.
  - `withdraw(assets, receiver, owner)` e `redeem(shares, receiver, owner)`:
    - Verificam `notPaused`.
    - Chamam `_beforeWithdraw(assetsNeeded)` antes do saque.

- Logica de yield:
  - `_afterDeposit()`:
    - Calcula `local` (saldo no vault) e `target = totalAssets * liquidityBps / 10_000`.
    - Se `local > target`, aprova e aloca a diferenca para a strategy.
  - `_beforeWithdraw(assetsNeeded)`:
    - Se saldo local e suficiente, nao faz nada.
    - Caso contrario, chama `strategy.deallocate` para trazer liquidez.

- `pricePerShare()` retorna `convertToAssets(1e18)` para consulta de preco por share.

### `contracts/templates/StrategyAaveConservative.sol`

Strategy template para alocar ativos na Aave de forma conservadora.

Estado:
- `initialized`: controla inicializacao unica.
- `asset`: endereco do token gerenciado.
- `vault`: endereco do vault autorizado.
- `pool`: `IAavePool`.
- `aToken`: `IAToken` para medir total gerenciado.

Modificadores:
- `onlyVault()`: apenas o vault pode chamar allocate/deallocate.
- `isInitialized()`: exige `initialized == true`.
- `alreadyInitialized()`: reverte se ja inicializada.

Funcoes:
- `initialize(asset, vault, initData)`:
  - `initData` contem `(pool, aToken)`.
  - Valida enderecos e marca `initialized`.
  - Define asset, vault, pool e aToken.
  - Chama `aToken.balanceOf(address(this))` como sanity check.
  - Emite `Initialized`.

- `allocate(assets)`:
  - Nao faz nada se `assets == 0`.
  - Aprova e chama `pool.supply`.
  - Emite `Allocated`.

- `deallocate(assets)`:
  - Nao faz nada se `assets == 0`.
  - Chama `pool.withdraw` e envia para o vault.
  - Emite `Deallocated`.

- `totalManagedAssets()`:
  - Retorna `aToken.balanceOf(address(this))`.

### `contracts/handlers/AaveConservativeHandler.sol`

Handler que cria `initData` para o template Aave.

Estado:
- `aavePoolAllowed`: allowlist de pools.
- `aaveDataProviderAllowed`: allowlist de data providers.

Eventos:
- `AavePoolAllowedSet` e `AaveDataProviderAllowedSet`.

Funcoes:
- `handlerId()`: retorna `keccak256("AAVE_CONSERVATIVE_HANDLER")`.
- `setAavePoolAllowed(pool, allowed)` e `setAaveDataProviderAllowed(provider, allowed)`:
  - Apenas owner, valida endereco.

- `buildInitData(asset, params)`:
  - `params` contem `(aavePool, dataProvider)`.
  - Valida enderecos e allowlists.
  - Usa `IAaveProtocolDataProvider` para obter `aToken`.
  - Reverte se asset nao e suportado.
  - Retorna `abi.encode(aavePool, aToken)` para a strategy.

### `contracts/factory/StrategyFactory.sol`

Factory que cria clones de strategies a partir de templates.

Estado:
- `strategyRegistry`: registry de strategies.
- `handlerRegistry`: registry de handlers.
- `templateConfig`: mapa `template -> {allowed, handler}`.

Eventos:
- `StrategyRegistrySet`, `HandlerRegistrySet`, `TemplateConfigured`.
- `StrategyCreated`.

Funcoes:
- `setStrategyRegistry(newRegistry)` e `setHandlerRegistry(newRegistry)`:
  - Apenas owner.
- `configureTemplate(template, handler, allowed)`:
  - Define qual handler valida o template e se o template esta allowlisted.

- `createStrategy(template, asset, vault, params, riskTier, metadataURI)`:
  - Valida enderecos e busca `TemplateConfig`.
  - Reverte se template nao permitido ou handler ausente.
  - Exige `handlerRegistry` configurado e handler aprovado.
  - Chama `handler.buildInitData(asset, params)`.
  - Cria clone do template (`EIP-1167`).
  - Inicializa a strategy com `asset`, `vault`, `initData`.
  - Registra no `StrategyRegistry` (status inicial `Unverified`).
  - Emite `StrategyCreated`.

### `contracts/factory/VaultFactory.sol`

Factory que cria clones de vaults Velt.

Estado:
- `veltTemplate`: implementacao clonada do vault.
- `vaultRegistry`: registry de vaults.
- `strategyRegistry`: registry de strategies (para curadoria).
- `protocolOwner`: owner padrao de vaults oficiais.

Eventos:
- `VeltTemplateSet`, `VaultRegistrySet`, `StrategyRegistrySet`, `ProtocolOwnerSet`.
- `VaultCreated`.

Modificadores:
- `validateCreateParams(liquidityBps, cap)`: valida bps e cap.
- `requireStrategyApproved(strategy)`: exige status Approved.
- `requireStrategyApprovedOrUnverified(strategy)`: permite Approved ou Unverified.

Funcoes:
- `setVeltTemplate`, `setVaultRegistry`, `setStrategyRegistry`, `setProtocolOwner`:
  - Apenas owner.

- `createOfficialVault(...)`:
  - Exige strategy Approved.
  - Clona `veltTemplate`.
  - Inicializa o vault com `protocolOwner` como owner.
  - Registra no `VaultRegistry` como `Official`.
  - Emite `VaultCreated`.

- `createCommunityVault(...)`:
  - Permite strategy Approved ou Unverified.
  - Clona `veltTemplate`.
  - Inicializa o vault com `msg.sender` como owner.
  - Registra no `VaultRegistry` como `Community`.
  - Emite `VaultCreated`.

### `contracts/registry/StrategyRegistry.sol`

Registry de strategies, controlado por owner, escrito apenas pela factory.

Estado:
- `factory`: endereco autorizado a registrar.
- `strategies`: map `strategy -> StrategyInfo`.
- `strategyList`: lista para enumeracao.

Funcoes:
- `setFactory(newFactory)`:
  - Apenas owner.
- `registerStrategy(...)`:
  - Apenas factory.
  - Valida enderecos e riskTier (1..5).
  - Status inicial `Unverified`.
- `setStatus`, `updateMetadata`, `setRiskTier`:
  - Apenas owner.
- `getInfo`, `getStatus`, `isApproved`, `totalStrategies`, `strategyAt`.

### `contracts/registry/VaultRegistry.sol`

Registry de vaults, controlado por owner, escrito apenas pela factory.

Estado:
- `factory`: endereco autorizado a registrar.
- `vaults`: map `vault -> VaultInfo`.
- `vaultList`: lista para enumeracao.

Funcoes:
- `setFactory(newFactory)`:
  - Apenas owner.
- `registerVault(...)`:
  - Apenas factory.
  - Valida enderecos e riskTier (1..5).
  - Status inicial `Unlisted`.
- `setStatus`, `updateMetadata`, `setRiskTier`:
  - Apenas owner.
- `getInfo`, `getStatus`, `totalVaults`, `vaultAt`.

### `contracts/registry/HandlerRegistry.sol`

Registry de handlers que constroem initData de templates.

Estado:
- `handlers`: map `handler -> HandlerInfo`.
- `handlerList`: lista para enumeracao.

Funcoes:
- `registerHandler(handler)`:
  - Apenas owner.
  - Lê `handlerId()` do handler.
  - Salva com status inicial `Inactive`.
- `setHandlerStatus(handler, newStatus)`:
  - Apenas owner.
- `getStatus`, `getHandlerId`, `getInfo`, `exists`.
- `totalHandlers`, `handlerAt`.

## Scripts e exemplos

### `scripts/send-op-tx.ts`

Script de exemplo que conecta a rede `hardhatOp` e envia uma transacao simples (1 wei) do signer para ele mesmo. Serve para validar conectividade e suporte ao chainType OP.

### `ignition/modules/Counter.ts` e `test/Counter.ts`

Arquivos de exemplo do Hardhat (Counter). O contrato `Counter` nao existe em `contracts/`, entao:
- `npx hardhat test` deve falhar caso esses testes sejam executados.
- Caso queira usar, adicione um contrato `Counter.sol` ou remova/atualize os testes.

## Fluxo completo (end-to-end)

Abaixo esta o fluxo completo do protocolo, desde configuracao inicial ate depositos e resgates.

### 1) Bootstrap e curadoria (admin)

1. Deploy de contratos base:
   - `HandlerRegistry`, `StrategyRegistry`, `VaultRegistry`.
   - Templates: `StrategyAaveConservative` e `Velt` (implementacoes).
   - Factories: `StrategyFactory` e `VaultFactory`.
   - Handlers: `AaveConservativeHandler`.

2. Configurar registries/factories:
   - `StrategyRegistry.setFactory(StrategyFactory)`.
   - `VaultRegistry.setFactory(VaultFactory)`.
   - `StrategyFactory.setHandlerRegistry(HandlerRegistry)`.

3. Registrar e aprovar o handler:
   - `HandlerRegistry.registerHandler(AaveConservativeHandler)`.
   - `HandlerRegistry.setHandlerStatus(handler, Approved)`.

4. Configurar template:
   - `StrategyFactory.configureTemplate(template, handler, true)`.

### 2) Criacao de strategy (usuario)

Fluxo:

```
Usuario
  -> StrategyFactory.createStrategy(template, asset, vault, params, riskTier, metadata)
    -> valida template/handler
    -> handler.buildInitData(asset, params)
    -> clone do template (EIP-1167)
    -> strategy.initialize(asset, vault, initData)
    -> StrategyRegistry.registerStrategy(..., status = Unverified)
    -> emite StrategyCreated
```

Notas:
- `params` e interpretado pelo handler (no caso Aave: pool + dataProvider).
- `riskTier` deve ser 1..5.

### 3) Criacao de vault (usuario)

Fluxo oficial:

```
Usuario
  -> VaultFactory.createOfficialVault(...)
    -> exige strategy Approved
    -> clone Velt
    -> Velt.initialize(..., owner = protocolOwner)
    -> VaultRegistry.registerVault(..., type = Official)
    -> emite VaultCreated
```

Fluxo community:

```
Usuario
  -> VaultFactory.createCommunityVault(...)
    -> strategy Approved ou Unverified
    -> clone Velt
    -> Velt.initialize(..., owner = msg.sender)
    -> VaultRegistry.registerVault(..., type = Community)
    -> emite VaultCreated
```

### 4) Depositos e resgates (usuarios finais)

Fluxo de deposito/mint:

```
Usuario
  -> Velt.deposit / Velt.mint
    -> ERC4626 deposita e emite shares
    -> _afterDeposit:
         calcula target = totalAssets * liquidityBps / 10_000
         se saldo local > target:
           aloca excedente via strategy.allocate
```

Fluxo de withdraw/redeem:

```
Usuario
  -> Velt.withdraw / Velt.redeem
    -> _beforeWithdraw:
         se saldo local < assetsNeeded:
           strategy.deallocate(assetsNeeded - local)
    -> ERC4626 queima shares e transfere assets
```

## Regras e invariantes importantes

- `riskTier` sempre entre 1 e 5.
- `liquidityBps` sempre entre 0 e 10_000.
- `maxTotalAssets` nunca zero.
- Strategy precisa ter `asset` igual ao asset do vault.
- Strategies so podem ser criadas via `StrategyFactory` (curadoria no template + handler).
- Registries so registram via factory.