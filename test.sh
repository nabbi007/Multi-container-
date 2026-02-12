#!/bin/bash

# Test script to verify the application

echo "=== Testing Multi-Container Application ==="
echo ""

echo "1. Testing root endpoint..."
curl -s http://localhost:5000
echo -e "\n"

echo "2. Testing health endpoint..."
curl -s http://localhost:5000/health
echo -e "\n"

echo "3. Testing users endpoint..."
curl -s http://localhost:5000/users
echo -e "\n"

echo "=== Tests Complete ==="
