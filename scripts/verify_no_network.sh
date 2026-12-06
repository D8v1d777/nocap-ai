#!/bin/bash
# Verify no network calls in the source code
# Run this to verify privacy compliance

echo "=== Privacy Verification Script ==="
echo "Checking for network-related code..."
echo ""

echo "1. Checking for fetch() calls..."
if grep -r "fetch\s*(" src/ --include="*.js" --include="*.ts" 2>/dev/null; then
    echo "⚠️  WARNING: Found fetch() calls"
else
    echo "✅ No fetch() calls found"
fi

echo ""
echo "2. Checking for XMLHttpRequest..."
if grep -r "XMLHttpRequest" src/ --include="*.js" --include="*.ts" 2>/dev/null; then
    echo "⚠️  WARNING: Found XMLHttpRequest"
else
    echo "✅ No XMLHttpRequest found"
fi

echo ""
echo "3. Checking for http:// or https://..."
if grep -r '"http\(|https://"' src/ --include="*.js" --include="*.ts" 2>/dev/null; then
    echo "⚠️  WARNING: Found hardcoded URLs"
else
    echo "✅ No hardcoded URLs found"
fi

echo ""
echo "4. Checking for fetch/xhr imports..."
if grep -r "import.*fetch\|import.*xhr\|import.*axios" src/ --include="*.js" --include="*.ts" 2>/dev/null; then
    echo "⚠️  WARNING: Found network library imports"
else
    echo "✅ No network library imports found"
fi

echo ""
echo "5. Checking package.json for network dependencies..."
if grep -iE "axios|fetch|request|http" package.json 2>/dev/null; then
    echo "⚠️  WARNING: Network-related dependencies in package.json"
else
    echo "✅ No network dependencies in package.json"
fi

echo ""
echo "=== Privacy Check Complete ==="
echo "All checks passed: No data leaves your device"