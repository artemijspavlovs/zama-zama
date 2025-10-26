#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR/.."

# Default to local endpoint, override with ENDPOINT environment variable
ENDPOINT=${ENDPOINT:-http://localhost:8000}
API_KEY=${API_KEY:-favorite-cresting-flyer}

echo "=== API Testing Script ==="
echo "Endpoint: $ENDPOINT"
echo "API Key: $API_KEY"
echo ""

cd "$PROJECT_ROOT"

# Only start docker-compose if testing locally
if [[ "$ENDPOINT" == "http://localhost:8000" ]]; then
    if ! docker-compose ps | grep -q "Up"; then
        echo "Starting services..."
        docker-compose up -d
        echo "Waiting for services to be healthy (30s)..."
        sleep 30
    fi
fi

echo "Testing endpoints..."
echo ""

echo "1. Testing health endpoint..."
HEALTH_RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" $ENDPOINT/healthz)
if [ "$HEALTH_RESPONSE" -eq 200 ]; then
    echo "   ✅ Health check passed (200)"
else
    echo "   ❌ Health check failed ($HEALTH_RESPONSE)"
    exit 1
fi

echo "2. Testing /persons endpoint with API key..."
PERSONS_RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" -H "X-API-Key: $API_KEY" $ENDPOINT/persons)
if [ "$PERSONS_RESPONSE" -eq 200 ]; then
    echo "   ✅ API call successful (200)"
elif [ "$PERSONS_RESPONSE" -eq 429 ]; then
    echo "   ⚠️  Rate limit active from previous test run (429)"
    echo "   💡 Wait 1 minute or restart: docker-compose restart gateway"
else
    echo "   ❌ API call failed ($PERSONS_RESPONSE)"
    exit 1
fi

echo "3. Testing /persons endpoint without API key..."
NO_AUTH_RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" $ENDPOINT/persons)
if [ "$NO_AUTH_RESPONSE" -eq 401 ]; then
    echo "   ✅ Unauthorized response as expected (401)"
else
    echo "   ⚠️  Expected 401, got $NO_AUTH_RESPONSE"
fi

echo "4. Testing rate limiting (3 req/sec limit)..."
if [ "$PERSONS_RESPONSE" -eq 429 ]; then
    echo "   ✅ Rate limiting already active (limit working)"
else
    RATE_LIMIT_HIT=false
    for i in {1..8}; do
        RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" -H "X-API-Key: $API_KEY" $ENDPOINT/persons)
        if [ "$RESPONSE" -eq 429 ]; then
            RATE_LIMIT_HIT=true
            echo "   ✅ Rate limiting working (got 429 after $i requests)"
            break
        fi
    done

    if [ "$RATE_LIMIT_HIT" = false ]; then
        echo "   ⚠️  Rate limit not triggered"
    fi
fi

echo "5. Testing /healthz is not rate limited..."
ALL_HEALTH_SUCCESS=true
for i in {1..10}; do
    HEALTH_CHECK=$(curl -s -o /dev/null -w "%{http_code}" $ENDPOINT/healthz)
    if [ "$HEALTH_CHECK" -ne 200 ]; then
        ALL_HEALTH_SUCCESS=false
        echo "   ❌ Health check failed on request $i (got $HEALTH_CHECK)"
        break
    fi
done

if [ "$ALL_HEALTH_SUCCESS" = true ]; then
    echo "   ✅ Health endpoint not rate limited (10 consecutive requests succeeded)"
else
    echo "   ❌ Health endpoint should not be rate limited"
    exit 1
fi

echo ""
echo "=== Test Summary ==="
echo "✅ All critical tests passed!"
echo ""
echo "Endpoint tested: $ENDPOINT"
echo ""
echo "Example API calls:"
echo "  curl -H \"X-API-Key: $API_KEY\" $ENDPOINT/persons"
echo "  curl -H \"X-API-Key: $API_KEY\" $ENDPOINT/persons/123"
