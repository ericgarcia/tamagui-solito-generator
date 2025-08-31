#!/bin/bash

# Infisical Setup Script
# This script initializes Infisical with your project secrets

set -e

PROJECT_NAME="{{projectName}}"
ENVIRONMENT="${1:-development}"
INFISICAL_URL="${INFISICAL_URL:-http://localhost:8080}"

echo "🔐 Setting up Infisical for $PROJECT_NAME ($ENVIRONMENT environment)"

# Check if Infisical CLI is installed
if ! command -v infisical &> /dev/null; then
    echo "📦 Installing Infisical CLI..."
    curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.alpine.sh' | sudo -E bash
    sudo apt-get update && sudo apt-get install -y infisical
fi

# Function to wait for Infisical to be ready
wait_for_infisical() {
    echo "⏳ Waiting for Infisical to be ready..."
    max_attempts=30
    attempt=0
    
    while [ $attempt -lt $max_attempts ]; do
        if curl -s "$INFISICAL_URL/api/status" > /dev/null 2>&1; then
            echo "✅ Infisical is ready!"
            return 0
        fi
        
        attempt=$((attempt + 1))
        echo "  Attempt $attempt/$max_attempts..."
        sleep 2
    done
    
    echo "❌ Infisical did not become ready in time"
    return 1
}

# Function to generate random secrets
generate_secret() {
    openssl rand -base64 32 | tr -d '\n'
}

# Wait for Infisical to be ready
wait_for_infisical

# Login to Infisical (first time setup)
echo "📝 Please complete Infisical setup:"
echo "1. Open $INFISICAL_URL in your browser"
echo "2. Create an admin account"
echo "3. Create a new project called '$PROJECT_NAME'"
echo "4. Generate a service token for the '$ENVIRONMENT' environment"
echo ""
read -p "Press Enter when you've completed the setup..."

# Get service token
echo ""
read -p "Enter your Infisical service token: " SERVICE_TOKEN

# Export for use
export INFISICAL_TOKEN="$SERVICE_TOKEN"

# Create .infisical.json configuration
cat > .infisical.json <<EOF
{
  "version": "1.0",
  "project": {
    "id": "$(infisical projects list --token=$SERVICE_TOKEN | grep $PROJECT_NAME | awk '{print $1}')"
  },
  "api": {
    "url": "$INFISICAL_URL"
  }
}
EOF

echo "📁 Created .infisical.json configuration"

# Initialize secrets for different environments
for ENV in development staging production; do
    echo ""
    echo "🔧 Setting up secrets for $ENV environment..."
    
    # Database
    infisical secrets set DATABASE_URL="postgresql://user:pass@localhost:5432/$PROJECT_NAME" \
        --env=$ENV --path=/database --token=$SERVICE_TOKEN
    
    # Redis
    infisical secrets set REDIS_URL="redis://localhost:6379" \
        --env=$ENV --path=/cache --token=$SERVICE_TOKEN
    
    # Authentication
    infisical secrets set NEXTAUTH_SECRET="$(generate_secret)" \
        --env=$ENV --path=/auth --token=$SERVICE_TOKEN
    
    infisical secrets set NEXTAUTH_URL="http://localhost:3000" \
        --env=$ENV --path=/auth --token=$SERVICE_TOKEN
    
    # AWS Cognito
    infisical secrets set COGNITO_CLIENT_ID="your-cognito-client-id" \
        --env=$ENV --path=/auth --token=$SERVICE_TOKEN
    
    infisical secrets set COGNITO_CLIENT_SECRET="your-cognito-client-secret" \
        --env=$ENV --path=/auth --token=$SERVICE_TOKEN
    
    infisical secrets set COGNITO_USER_POOL_ID="your-user-pool-id" \
        --env=$ENV --path=/auth --token=$SERVICE_TOKEN
    
    # JWT Secrets
    infisical secrets set JWT_SECRET="$(generate_secret)" \
        --env=$ENV --path=/auth --token=$SERVICE_TOKEN
    
    # Email
    infisical secrets set SMTP_HOST="smtp.gmail.com" \
        --env=$ENV --path=/email --token=$SERVICE_TOKEN
    
    infisical secrets set SMTP_PORT="587" \
        --env=$ENV --path=/email --token=$SERVICE_TOKEN
    
    infisical secrets set SMTP_USER="noreply@example.com" \
        --env=$ENV --path=/email --token=$SERVICE_TOKEN
    
    infisical secrets set SMTP_PASSWORD="your-smtp-password" \
        --env=$ENV --path=/email --token=$SERVICE_TOKEN
    
    # S3 Storage
    infisical secrets set AWS_ACCESS_KEY_ID="your-access-key" \
        --env=$ENV --path=/aws --token=$SERVICE_TOKEN
    
    infisical secrets set AWS_SECRET_ACCESS_KEY="your-secret-key" \
        --env=$ENV --path=/aws --token=$SERVICE_TOKEN
    
    infisical secrets set AWS_REGION="us-east-1" \
        --env=$ENV --path=/aws --token=$SERVICE_TOKEN
    
    infisical secrets set S3_BUCKET="$PROJECT_NAME-uploads" \
        --env=$ENV --path=/aws --token=$SERVICE_TOKEN
    
    # API Keys
    infisical secrets set STRIPE_SECRET_KEY="sk_test_..." \
        --env=$ENV --path=/api-keys --token=$SERVICE_TOKEN
    
    infisical secrets set STRIPE_WEBHOOK_SECRET="whsec_..." \
        --env=$ENV --path=/api-keys --token=$SERVICE_TOKEN
    
    echo "✅ Secrets configured for $ENV"
done

# Create .env.infisical for local development
cat > .env.infisical <<EOF
# Infisical Configuration
INFISICAL_TOKEN=$SERVICE_TOKEN
INFISICAL_ENVIRONMENT=$ENVIRONMENT
INFISICAL_API_URL=$INFISICAL_URL
INFISICAL_PROJECT_ID=$(infisical projects list --token=$SERVICE_TOKEN | grep $PROJECT_NAME | awk '{print $1}')

# These will be populated from Infisical
# Run: infisical run -- npm run dev
EOF

echo ""
echo "✨ Infisical setup complete!"
echo ""
echo "📋 Next steps:"
echo "1. Update the secret values in Infisical dashboard"
echo "2. Generate service tokens for each environment"
echo "3. Add service tokens to your CI/CD pipeline"
echo ""
echo "🚀 To run your application with Infisical secrets:"
echo "   infisical run -- npm run dev"
echo ""
echo "📥 To pull secrets to .env file:"
echo "   infisical pull --env=$ENVIRONMENT --path=/ > .env"
echo ""
echo "🔄 To sync secrets from .env to Infisical:"
echo "   infisical push --env=$ENVIRONMENT --path=/"