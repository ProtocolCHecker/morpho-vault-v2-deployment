// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console} from "forge-std/Script.sol";

// =============================================================================
// INTERFACES (minimal interfaces to avoid import issues)
// =============================================================================

interface IERC20 {
    function decimals() external view returns (uint8);
    function symbol() external view returns (string memory);
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

interface IVaultV2Factory {
    function createVaultV2(address owner, address asset, bytes32 salt) external returns (address);
    function isVaultV2(address account) external view returns (bool);
}

interface IMorphoVaultV1AdapterFactory {
    function createMorphoVaultV1Adapter(address parentVault, address morphoVaultV1) external returns (address);
}

interface IMorphoMarketV1AdapterV2Factory {
    function createMorphoMarketV1AdapterV2(address parentVault) external returns (address);
}

interface IVaultV1 {
    function asset() external view returns (address);
}

interface IVaultV2 {
    // Getters
    function asset() external view returns (address);
    function owner() external view returns (address);
    function curator() external view returns (address);
    function totalAssets() external view returns (uint256);
    function decimals() external view returns (uint8);
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);

    // Owner functions
    function setOwner(address newOwner) external;
    function setCurator(address newCurator) external;
    function setIsSentinel(address account, bool newIsSentinel) external;
    function setName(string memory newName) external;
    function setSymbol(string memory newSymbol) external;

    // Curator functions (timelockable)
    function submit(bytes calldata data) external;
    function setIsAllocator(address account, bool newIsAllocator) external;
    function setAdapterRegistry(address newAdapterRegistry) external;
    function addAdapter(address account) external;
    function removeAdapter(address account) external;
    function setReceiveSharesGate(address newReceiveSharesGate) external;
    function setSendSharesGate(address newSendSharesGate) external;
    function setReceiveAssetsGate(address newReceiveAssetsGate) external;
    function setSendAssetsGate(address newSendAssetsGate) external;
    function increaseAbsoluteCap(bytes memory idData, uint256 newAbsoluteCap) external;
    function increaseRelativeCap(bytes memory idData, uint256 newRelativeCap) external;
    function decreaseAbsoluteCap(bytes memory idData, uint256 newAbsoluteCap) external;
    function decreaseRelativeCap(bytes memory idData, uint256 newRelativeCap) external;
    function increaseTimelock(bytes4 selector, uint256 newDuration) external;
    function decreaseTimelock(bytes4 selector, uint256 newDuration) external;
    function abdicate(bytes4 selector) external;
    function setPerformanceFee(uint256 newPerformanceFee) external;
    function setManagementFee(uint256 newManagementFee) external;
    function setPerformanceFeeRecipient(address newPerformanceFeeRecipient) external;
    function setManagementFeeRecipient(address newManagementFeeRecipient) external;
    function setForceDeallocatePenalty(address adapter, uint256 newForceDeallocatePenalty) external;

    // Allocator functions
    function allocate(address adapter, bytes memory data, uint256 assets) external;
    function deallocate(address adapter, bytes memory data, uint256 assets) external;
    function setLiquidityAdapterAndData(address newLiquidityAdapter, bytes memory newLiquidityData) external;
    function setMaxRate(uint256 newMaxRate) external;

    // User functions
    function deposit(uint256 assets, address onBehalf) external returns (uint256);
    function withdraw(uint256 assets, address receiver, address onBehalf) external returns (uint256);
}

// =============================================================================
// DEPLOYMENT CONFIGURATION STRUCT
// =============================================================================

struct DeploymentConfig {
    // Network
    string network;

    // Role addresses
    address owner;
    address curator;
    address allocator;
    address sentinel;

    // Vault info
    string vaultName;
    string vaultSymbol;

    // Target market
    address vaultV1;
    bool useMarketAdapter;

    // Security
    uint256 timelockDuration;

    // Fees
    uint256 performanceFee;
    address performanceFeeRecipient;
    uint256 managementFee;
    address managementFeeRecipient;

    // Caps
    uint256 absoluteCap;
    uint256 relativeCap;

    // Gates
    address receiveSharesGate;
    address sendSharesGate;
    address receiveAssetsGate;
    address sendAssetsGate;

    // Advanced
    uint256 deadDepositAmount;
    uint256 maxRate;
    uint256 forceDeallocatePenalty;

    // Contract addresses (network-specific)
    address vaultV2Factory;
    address morphoVaultV1AdapterFactory;
    address adapterRegistry;
    address morphoMarketV1AdapterV2Factory;
}

// =============================================================================
// DEPLOYMENT SCRIPT
// =============================================================================

contract DeployVaultV2 is Script {
    // Deployed addresses (set after deployment)
    address public deployedVault;
    address public deployedAdapter;

    // =============================================================================
    // MAIN ENTRY POINT
    // =============================================================================

    function run() external {
        console.log("==============================================");
        console.log("    MORPHO VAULT V2 DEPLOYMENT SCRIPT");
        console.log("==============================================");
        console.log("");

        // Load configuration from environment
        DeploymentConfig memory config = _loadConfig();

        // Validate configuration
        _validateConfig(config);

        // Display configuration summary
        _displayConfig(config);

        // Get deployer private key
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("");
        console.log("Deployer address:", deployer);
        console.log("");

        // Start broadcasting transactions
        vm.startBroadcast(deployerPrivateKey);

        // Execute deployment
        (address vault, address adapter) = _deploy(config, deployer);

        vm.stopBroadcast();

        // Store deployed addresses
        deployedVault = vault;
        deployedAdapter = adapter;

        // Display results
        _displayResults(vault, adapter, config);
    }

    // =============================================================================
    // CONFIGURATION LOADING
    // =============================================================================

    function _loadConfig() internal view returns (DeploymentConfig memory config) {
        console.log("Loading configuration from environment...");

        // Network
        config.network = vm.envString("NETWORK");

        // Role addresses
        config.owner = vm.envAddress("OWNER");
        config.curator = vm.envAddress("CURATOR");
        config.allocator = vm.envAddress("ALLOCATOR");
        config.sentinel = vm.envOr("SENTINEL", address(0));

        // Vault info
        config.vaultName = vm.envOr("VAULT_NAME", string("Morpho Vault V2"));
        config.vaultSymbol = vm.envOr("VAULT_SYMBOL", string("mvTOKEN"));

        // Target market
        config.vaultV1 = vm.envAddress("VAULT_V1");
        config.useMarketAdapter = vm.envOr("USE_MARKET_ADAPTER", false);

        // Security
        config.timelockDuration = vm.envOr("TIMELOCK_DURATION", uint256(0));

        // Fees
        config.performanceFee = vm.envOr("PERFORMANCE_FEE", uint256(0));
        config.performanceFeeRecipient = vm.envOr("PERFORMANCE_FEE_RECIPIENT", address(0));
        config.managementFee = vm.envOr("MANAGEMENT_FEE", uint256(0));
        config.managementFeeRecipient = vm.envOr("MANAGEMENT_FEE_RECIPIENT", address(0));

        // Caps
        config.absoluteCap = vm.envOr("ABSOLUTE_CAP", type(uint128).max);
        config.relativeCap = vm.envOr("RELATIVE_CAP", uint256(1e18));

        // Gates
        config.receiveSharesGate = vm.envOr("RECEIVE_SHARES_GATE", address(0));
        config.sendSharesGate = vm.envOr("SEND_SHARES_GATE", address(0));
        config.receiveAssetsGate = vm.envOr("RECEIVE_ASSETS_GATE", address(0));
        config.sendAssetsGate = vm.envOr("SEND_ASSETS_GATE", address(0));

        // Advanced
        config.deadDepositAmount = vm.envOr("DEAD_DEPOSIT_AMOUNT", uint256(0));
        config.maxRate = vm.envOr("MAX_RATE", uint256(6341958396)); // 200% APR (200e16 / 365 days)
        config.forceDeallocatePenalty = vm.envOr("FORCE_DEALLOCATE_PENALTY", uint256(0));

        // Load network-specific contract addresses
        if (keccak256(bytes(config.network)) == keccak256(bytes("base"))) {
            config.vaultV2Factory = vm.envAddress("BASE_VAULT_V2_FACTORY");
            config.morphoVaultV1AdapterFactory = vm.envAddress("BASE_MORPHO_VAULT_V1_ADAPTER_FACTORY");
            config.adapterRegistry = vm.envAddress("BASE_ADAPTER_REGISTRY");
            config.morphoMarketV1AdapterV2Factory = vm.envOr("BASE_MORPHO_MARKET_V1_ADAPTER_V2_FACTORY", address(0));
        } else {
            config.vaultV2Factory = vm.envAddress("MAINNET_VAULT_V2_FACTORY");
            config.morphoVaultV1AdapterFactory = vm.envAddress("MAINNET_MORPHO_VAULT_V1_ADAPTER_FACTORY");
            config.adapterRegistry = vm.envAddress("MAINNET_ADAPTER_REGISTRY");
            config.morphoMarketV1AdapterV2Factory = vm.envOr("MAINNET_MORPHO_MARKET_V1_ADAPTER_V2_FACTORY", address(0));
        }

        console.log("Configuration loaded successfully!");
        return config;
    }

    // =============================================================================
    // CONFIGURATION VALIDATION
    // =============================================================================

    function _validateConfig(DeploymentConfig memory config) internal pure {
        require(config.owner != address(0), "Owner address is required");
        require(config.curator != address(0), "Curator address is required");
        require(config.allocator != address(0), "Allocator address is required");
        require(config.vaultV1 != address(0), "VaultV1 address is required");
        require(config.vaultV2Factory != address(0), "VaultV2Factory address is required");
        require(config.morphoVaultV1AdapterFactory != address(0), "MorphoVaultV1AdapterFactory is required");
        require(config.performanceFee <= 0.5e18, "Performance fee cannot exceed 50%");
        require(config.managementFee <= 1585489599, "Management fee cannot exceed 5%/year"); // 0.05e18 / 365 days
        require(config.forceDeallocatePenalty <= 0.02e18, "Force deallocate penalty cannot exceed 2%");

        // Fee recipient validation
        if (config.performanceFee > 0) {
            require(config.performanceFeeRecipient != address(0), "Performance fee recipient required");
        }
        if (config.managementFee > 0) {
            require(config.managementFeeRecipient != address(0), "Management fee recipient required");
        }
    }

    // =============================================================================
    // CONFIGURATION DISPLAY
    // =============================================================================

    function _displayConfig(DeploymentConfig memory config) internal pure {
        console.log("");
        console.log("----------------------------------------------");
        console.log("              CONFIGURATION SUMMARY");
        console.log("----------------------------------------------");
        console.log("");
        console.log("Network:", config.network);
        console.log("");
        console.log("ROLES:");
        console.log("  Owner:", config.owner);
        console.log("  Curator:", config.curator);
        console.log("  Allocator:", config.allocator);
        console.log("  Sentinel:", config.sentinel);
        console.log("");
        console.log("VAULT INFO:");
        console.log("  Name:", config.vaultName);
        console.log("  Symbol:", config.vaultSymbol);
        console.log("  Target VaultV1:", config.vaultV1);
        console.log("");
        console.log("SECURITY:");
        console.log("  Timelock Duration:", config.timelockDuration, "seconds");
        console.log("");
        console.log("----------------------------------------------");
    }

    // =============================================================================
    // DEPLOYMENT EXECUTION
    // =============================================================================

    function _deploy(DeploymentConfig memory config, address deployer) internal returns (address vault, address adapter) {
        // Get underlying asset from VaultV1
        address underlyingAsset = IVaultV1(config.vaultV1).asset();
        console.log("");
        console.log("Underlying asset:", underlyingAsset);
        console.log("Asset symbol:", IERC20(underlyingAsset).symbol());
        console.log("Asset decimals:", IERC20(underlyingAsset).decimals());

        // =========================================================================
        // PHASE 1: Deploy VaultV2 Instance
        // =========================================================================
        console.log("");
        console.log("PHASE 1: Deploying VaultV2 instance...");

        bytes32 salt = keccak256(abi.encodePacked(block.timestamp, deployer, config.vaultName));
        vault = IVaultV2Factory(config.vaultV2Factory).createVaultV2(deployer, underlyingAsset, salt);

        console.log("  VaultV2 deployed at:", vault);

        // =========================================================================
        // PHASE 2: Set Temporary Permissions
        // =========================================================================
        console.log("");
        console.log("PHASE 2: Setting temporary permissions...");

        IVaultV2(vault).setCurator(deployer);
        console.log("  Deployer set as temporary curator");

        // =========================================================================
        // PHASE 3: Deploy Adapter
        // =========================================================================
        console.log("");
        console.log("PHASE 3: Deploying adapter...");

        adapter = IMorphoVaultV1AdapterFactory(config.morphoVaultV1AdapterFactory)
            .createMorphoVaultV1Adapter(vault, config.vaultV1);

        console.log("  MorphoVaultV1Adapter deployed at:", adapter);

        // =========================================================================
        // PHASE 4: Submit Timelocked Configuration
        // =========================================================================
        console.log("");
        console.log("PHASE 4: Submitting timelocked configuration...");

        IVaultV2 v = IVaultV2(vault);
        bytes memory adapterIdData = abi.encode("this", adapter);

        // Submit all required configurations
        v.submit(abi.encodeCall(v.setIsAllocator, (deployer, true)));
        v.submit(abi.encodeCall(v.setAdapterRegistry, (config.adapterRegistry)));
        v.submit(abi.encodeCall(v.addAdapter, (adapter)));
        v.submit(abi.encodeCall(v.setLiquidityAdapterAndData, (adapter, bytes(""))));
        v.submit(abi.encodeCall(v.increaseAbsoluteCap, (adapterIdData, config.absoluteCap)));
        v.submit(abi.encodeCall(v.increaseRelativeCap, (adapterIdData, config.relativeCap)));

        console.log("  Configuration submitted");

        // =========================================================================
        // PHASE 5: Execute Configuration (timelock = 0 initially)
        // =========================================================================
        console.log("");
        console.log("PHASE 5: Executing configuration...");

        // Execute all configurations
        v.setIsAllocator(deployer, true);
        v.setAdapterRegistry(config.adapterRegistry);
        v.addAdapter(adapter);
        v.setLiquidityAdapterAndData(adapter, bytes(""));
        v.increaseAbsoluteCap(adapterIdData, config.absoluteCap);
        v.increaseRelativeCap(adapterIdData, config.relativeCap);

        // Set max rate (allocator function)
        v.setMaxRate(config.maxRate);

        // Abdicate adapter registry (make it permanent)
        v.submit(abi.encodeCall(v.abdicate, (IVaultV2.setAdapterRegistry.selector)));
        v.abdicate(IVaultV2.setAdapterRegistry.selector);

        console.log("  Configuration executed");
        console.log("  Adapter registry abdicated (permanent)");

        // =========================================================================
        // PHASE 6: Configure Optional Features
        // =========================================================================
        console.log("");
        console.log("PHASE 6: Configuring optional features...");

        // Configure gates if specified
        if (config.receiveSharesGate != address(0)) {
            v.submit(abi.encodeCall(v.setReceiveSharesGate, (config.receiveSharesGate)));
            v.setReceiveSharesGate(config.receiveSharesGate);
            console.log("  Receive shares gate set");
        }
        if (config.sendSharesGate != address(0)) {
            v.submit(abi.encodeCall(v.setSendSharesGate, (config.sendSharesGate)));
            v.setSendSharesGate(config.sendSharesGate);
            console.log("  Send shares gate set");
        }
        if (config.receiveAssetsGate != address(0)) {
            v.submit(abi.encodeCall(v.setReceiveAssetsGate, (config.receiveAssetsGate)));
            v.setReceiveAssetsGate(config.receiveAssetsGate);
            console.log("  Receive assets gate set");
        }
        if (config.sendAssetsGate != address(0)) {
            v.submit(abi.encodeCall(v.setSendAssetsGate, (config.sendAssetsGate)));
            v.setSendAssetsGate(config.sendAssetsGate);
            console.log("  Send assets gate set");
        }

        // Configure fees if specified
        if (config.performanceFee > 0) {
            v.submit(abi.encodeCall(v.setPerformanceFeeRecipient, (config.performanceFeeRecipient)));
            v.setPerformanceFeeRecipient(config.performanceFeeRecipient);
            v.submit(abi.encodeCall(v.setPerformanceFee, (config.performanceFee)));
            v.setPerformanceFee(config.performanceFee);
            console.log("  Performance fee configured");
        }
        if (config.managementFee > 0) {
            v.submit(abi.encodeCall(v.setManagementFeeRecipient, (config.managementFeeRecipient)));
            v.setManagementFeeRecipient(config.managementFeeRecipient);
            v.submit(abi.encodeCall(v.setManagementFee, (config.managementFee)));
            v.setManagementFee(config.managementFee);
            console.log("  Management fee configured");
        }

        // Configure force deallocate penalty if specified
        if (config.forceDeallocatePenalty > 0) {
            v.submit(abi.encodeCall(v.setForceDeallocatePenalty, (adapter, config.forceDeallocatePenalty)));
            v.setForceDeallocatePenalty(adapter, config.forceDeallocatePenalty);
            console.log("  Force deallocate penalty configured");
        }

        console.log("  Optional features configured");

        // =========================================================================
        // PHASE 7: Configure Timelocks
        // =========================================================================
        if (config.timelockDuration > 0) {
            console.log("");
            console.log("PHASE 7: Configuring timelocks...");

            bytes4[] memory selectors = new bytes4[](10);
            selectors[0] = IVaultV2.setReceiveSharesGate.selector;
            selectors[1] = IVaultV2.setSendSharesGate.selector;
            selectors[2] = IVaultV2.setReceiveAssetsGate.selector;
            selectors[3] = IVaultV2.addAdapter.selector;
            selectors[4] = IVaultV2.increaseAbsoluteCap.selector;
            selectors[5] = IVaultV2.increaseRelativeCap.selector;
            selectors[6] = IVaultV2.setForceDeallocatePenalty.selector;
            selectors[7] = IVaultV2.abdicate.selector;
            selectors[8] = IVaultV2.removeAdapter.selector;
            selectors[9] = IVaultV2.increaseTimelock.selector;

            for (uint256 i = 0; i < selectors.length; i++) {
                v.submit(abi.encodeCall(v.increaseTimelock, (selectors[i], config.timelockDuration)));
                v.increaseTimelock(selectors[i], config.timelockDuration);
            }

            console.log("  Timelocks configured for", selectors.length, "functions");
            console.log("  Duration:", config.timelockDuration, "seconds");
        } else {
            console.log("");
            console.log("PHASE 7: Skipping timelocks (duration = 0)");
        }

        // =========================================================================
        // PHASE 8: Transfer Roles to Final Addresses
        // =========================================================================
        console.log("");
        console.log("PHASE 8: Transferring roles to final addresses...");

        // Set final allocator (remove deployer, add final allocator)
        if (config.allocator != deployer) {
            v.submit(abi.encodeCall(v.setIsAllocator, (config.allocator, true)));
            v.setIsAllocator(config.allocator, true);
            v.submit(abi.encodeCall(v.setIsAllocator, (deployer, false)));
            v.setIsAllocator(deployer, false);
        }

        // Set vault name and symbol
        v.setName(config.vaultName);
        v.setSymbol(config.vaultSymbol);

        // Set sentinel if specified
        if (config.sentinel != address(0)) {
            v.setIsSentinel(config.sentinel, true);
            console.log("  Sentinel set:", config.sentinel);
        }

        // Set final curator
        v.setCurator(config.curator);
        console.log("  Curator set:", config.curator);

        // Transfer ownership last
        v.setOwner(config.owner);
        console.log("  Owner set:", config.owner);

        // =========================================================================
        // PHASE 9: Dead Deposit (Optional)
        // =========================================================================
        if (config.deadDepositAmount > 0) {
            console.log("");
            console.log("PHASE 9: Executing dead deposit...");

            IERC20(underlyingAsset).approve(vault, config.deadDepositAmount);
            v.deposit(config.deadDepositAmount, address(0xdead));

            console.log("  Dead deposit of", config.deadDepositAmount, "wei executed");
        }

        console.log("");
        console.log("==============================================");
        console.log("       DEPLOYMENT COMPLETED SUCCESSFULLY!");
        console.log("==============================================");

        return (vault, adapter);
    }

    // =============================================================================
    // RESULTS DISPLAY
    // =============================================================================

    function _displayResults(address vault, address adapter, DeploymentConfig memory config) internal view {
        console.log("");
        console.log("----------------------------------------------");
        console.log("              DEPLOYMENT RESULTS");
        console.log("----------------------------------------------");
        console.log("");
        console.log("DEPLOYED CONTRACTS:");
        console.log("  VaultV2:", vault);
        console.log("  Adapter:", adapter);
        console.log("");
        console.log("VAULT DETAILS:");
        console.log("  Name:", IVaultV2(vault).name());
        console.log("  Symbol:", IVaultV2(vault).symbol());
        console.log("  Asset:", IVaultV2(vault).asset());
        console.log("  Decimals:", IVaultV2(vault).decimals());
        console.log("");
        console.log("ROLES:");
        console.log("  Owner:", IVaultV2(vault).owner());
        console.log("  Curator:", IVaultV2(vault).curator());
        console.log("");
        console.log("----------------------------------------------");
        console.log("");
        console.log("NEXT STEPS:");
        console.log("1. Verify contracts on block explorer");
        console.log("2. Test deposit/withdraw functionality");
        console.log("3. Configure allocations via allocator");
        console.log("4. Share vault address with depositors");
        console.log("");

        if (keccak256(bytes(config.network)) == keccak256(bytes("base"))) {
            console.log("View on Basescan: https://basescan.org/address/", vault);
        } else {
            console.log("View on Etherscan: https://etherscan.io/address/", vault);
        }
    }
}
