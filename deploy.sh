#!/bin/bash

# =============================================================================
# MORPHO VAULT V2 DEPLOYMENT HELPER SCRIPT
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}"
echo "=============================================="
echo "    MORPHO VAULT V2 DEPLOYMENT HELPER"
echo "=============================================="
echo -e "${NC}"

# Check if .env exists
if [ ! -f .env ]; then
    echo -e "${RED}Error: .env file not found!${NC}"
    echo "Please run: cp .env.example .env"
    echo "Then edit .env with your configuration"
    exit 1
fi

# Load environment
source .env

# Validate required variables
echo -e "${YELLOW}Validating configuration...${NC}"

if [ -z "$PRIVATE_KEY" ] || [ "$PRIVATE_KEY" = "your_private_key_here_without_0x" ]; then
    echo -e "${RED}Error: PRIVATE_KEY not set in .env${NC}"
    exit 1
fi

if [ -z "$OWNER" ] || [ "$OWNER" = "0xYourOwnerAddress" ]; then
    echo -e "${RED}Error: OWNER not set in .env${NC}"
    exit 1
fi

if [ -z "$VAULT_V1" ]; then
    echo -e "${RED}Error: VAULT_V1 not set in .env${NC}"
    exit 1
fi

echo -e "${GREEN}Configuration valid!${NC}"
echo ""

# Display configuration summary
echo -e "${BLUE}Configuration Summary:${NC}"
echo "  Network: $NETWORK"
echo "  Owner: $OWNER"
echo "  Curator: $CURATOR"
echo "  Allocator: $ALLOCATOR"
echo "  Vault Name: $VAULT_NAME"
echo "  Target VaultV1: $VAULT_V1"
echo ""

# Ask for confirmation
read -p "Do you want to proceed with deployment? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled."
    exit 0
fi

echo ""
echo -e "${YELLOW}Starting deployment...${NC}"
echo ""

# Determine RPC URL based on network
if [ "$NETWORK" = "base" ]; then
    RPC_URL=$BASE_RPC_URL
    CHAIN_ID=8453
    EXPLORER="https://basescan.org"
else
    RPC_URL=$MAINNET_RPC_URL
    CHAIN_ID=1
    EXPLORER="https://etherscan.io"
fi

# Run the deployment
forge script script/DeployVaultV2.s.sol \
    --rpc-url $RPC_URL \
    --broadcast \
    -vvvv

echo ""
echo -e "${GREEN}=============================================="
echo "       DEPLOYMENT COMPLETED!"
echo "=============================================="
echo -e "${NC}"
echo ""
echo "Check your deployed contracts at:"
echo "  $EXPLORER"
echo ""
echo "Next steps:"
echo "  1. Verify contracts on block explorer"
echo "  2. Test deposit/withdraw"
echo "  3. Configure allocations"
