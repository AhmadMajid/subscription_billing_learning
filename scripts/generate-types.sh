#!/usr/bin/env bash

# Script to generate TypeScript types from OpenAPI specification
# This ensures type safety between backend API and frontend TypeScript code

set -e  # Exit on error

echo "🔧 Generating TypeScript types from OpenAPI spec..."

# Check if openapi-generator-cli is installed
if ! command -v openapi-generator-cli &> /dev/null; then
    echo "❌ openapi-generator-cli not found!"
    echo "📦 Installing openapi-generator-cli via npm..."
    npm install -g @openapitools/openapi-generator-cli
fi

# Set paths
SPEC_FILE="swagger/v1/swagger.yaml"
OUTPUT_DIR="frontend/generated"
TEMP_DIR="tmp/openapi-generator"

# Check if OpenAPI spec exists
if [ ! -f "$SPEC_FILE" ]; then
    echo "❌ OpenAPI spec not found at $SPEC_FILE"
    echo "💡 Run 'RAILS_ENV=test bundle exec rake rswag:specs:swaggerize' to generate it"
    exit 1
fi

# Clean previous generated files
echo "🧹 Cleaning previous generated files..."
rm -rf "$OUTPUT_DIR"
rm -rf "$TEMP_DIR"

# Generate TypeScript types
echo "⚙️  Generating TypeScript types..."
openapi-generator-cli generate \
    -i "$SPEC_FILE" \
    -g typescript-fetch \
    -o "$OUTPUT_DIR" \
    --additional-properties=\
typescriptThreePlus=true,\
supportsES6=true,\
npmName=@subscription-billing/api,\
npmVersion=1.0.0,\
withInterfaces=true

echo "✅ TypeScript types generated successfully!"
echo "📁 Output directory: $OUTPUT_DIR"
echo ""
echo "📝 Generated files:"
ls -lh "$OUTPUT_DIR"
echo ""
echo "💡 Import types in your frontend code:"
echo "   import { User, Plan, Subscription } from '@/generated';"
echo ""
echo "🎉 Done!"
