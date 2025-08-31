// Infisical SDK Configuration for Next.js/Node.js

import { InfisicalClient } from '@infisical/sdk';

// Environment variables (set in .env or through Infisical itself)
const INFISICAL_CLIENT_ID = process.env.INFISICAL_CLIENT_ID;
const INFISICAL_CLIENT_SECRET = process.env.INFISICAL_CLIENT_SECRET;
const INFISICAL_PROJECT_ID = process.env.INFISICAL_PROJECT_ID;
const INFISICAL_ENVIRONMENT = process.env.INFISICAL_ENVIRONMENT || 'development';
const INFISICAL_API_URL = process.env.INFISICAL_API_URL || 'https://secrets.{{domain}}';

// Initialize Infisical client
let infisicalClient: InfisicalClient | null = null;

export async function getInfisicalClient(): Promise<InfisicalClient> {
  if (!infisicalClient) {
    if (!INFISICAL_CLIENT_ID || !INFISICAL_CLIENT_SECRET) {
      throw new Error('Infisical credentials not configured');
    }

    infisicalClient = new InfisicalClient({
      clientId: INFISICAL_CLIENT_ID,
      clientSecret: INFISICAL_CLIENT_SECRET,
      siteUrl: INFISICAL_API_URL,
      cacheTtl: 300, // Cache for 5 minutes
    });

    await infisicalClient.auth.universalAuth.login({
      clientId: INFISICAL_CLIENT_ID,
      clientSecret: INFISICAL_CLIENT_SECRET,
    });
  }

  return infisicalClient;
}

// Helper function to get secrets
export async function getSecret(key: string, path: string = '/'): Promise<string | undefined> {
  try {
    const client = await getInfisicalClient();
    
    const secret = await client.secrets.getSecret({
      secretName: key,
      environment: INFISICAL_ENVIRONMENT,
      projectId: INFISICAL_PROJECT_ID!,
      path,
    });

    return secret.secretValue;
  } catch (error) {
    console.error(`Failed to fetch secret ${key}:`, error);
    // Fall back to environment variable if Infisical fails
    return process.env[key];
  }
}

// Helper function to get multiple secrets
export async function getSecrets(keys: string[], path: string = '/'): Promise<Record<string, string>> {
  try {
    const client = await getInfisicalClient();
    
    const secrets = await client.secrets.listSecrets({
      environment: INFISICAL_ENVIRONMENT,
      projectId: INFISICAL_PROJECT_ID!,
      path,
    });

    const secretMap: Record<string, string> = {};
    
    for (const secret of secrets.secrets) {
      if (keys.includes(secret.secretKey)) {
        secretMap[secret.secretKey] = secret.secretValue;
      }
    }

    // Fall back to env vars for any missing secrets
    for (const key of keys) {
      if (!secretMap[key] && process.env[key]) {
        secretMap[key] = process.env[key]!;
      }
    }

    return secretMap;
  } catch (error) {
    console.error('Failed to fetch secrets from Infisical:', error);
    
    // Fall back to environment variables
    const secretMap: Record<string, string> = {};
    for (const key of keys) {
      if (process.env[key]) {
        secretMap[key] = process.env[key]!;
      }
    }
    return secretMap;
  }
}

// Helper function to set a secret (for admin operations)
export async function setSecret(
  key: string,
  value: string,
  path: string = '/'
): Promise<void> {
  try {
    const client = await getInfisicalClient();
    
    await client.secrets.createSecret({
      secretName: key,
      secretValue: value,
      environment: INFISICAL_ENVIRONMENT,
      projectId: INFISICAL_PROJECT_ID!,
      path,
      type: 'shared',
    });
  } catch (error) {
    // Try to update if create fails (secret might already exist)
    try {
      const client = await getInfisicalClient();
      
      await client.secrets.updateSecret({
        secretName: key,
        secretValue: value,
        environment: INFISICAL_ENVIRONMENT,
        projectId: INFISICAL_PROJECT_ID!,
        path,
      });
    } catch (updateError) {
      console.error(`Failed to set secret ${key}:`, updateError);
      throw updateError;
    }
  }
}

// Helper function to delete a secret
export async function deleteSecret(key: string, path: string = '/'): Promise<void> {
  try {
    const client = await getInfisicalClient();
    
    await client.secrets.deleteSecret({
      secretName: key,
      environment: INFISICAL_ENVIRONMENT,
      projectId: INFISICAL_PROJECT_ID!,
      path,
    });
  } catch (error) {
    console.error(`Failed to delete secret ${key}:`, error);
    throw error;
  }
}

// Load all secrets into process.env (for app initialization)
export async function loadSecretsToEnv(path: string = '/'): Promise<void> {
  try {
    const client = await getInfisicalClient();
    
    const secrets = await client.secrets.listSecrets({
      environment: INFISICAL_ENVIRONMENT,
      projectId: INFISICAL_PROJECT_ID!,
      path,
    });

    for (const secret of secrets.secrets) {
      if (!process.env[secret.secretKey]) {
        process.env[secret.secretKey] = secret.secretValue;
      }
    }

    console.log(`Loaded ${secrets.secrets.length} secrets from Infisical`);
  } catch (error) {
    console.error('Failed to load secrets from Infisical:', error);
    // Continue with existing environment variables
  }
}

// Audit log helper
export async function getSecretAuditLogs(
  secretName?: string,
  limit: number = 100
): Promise<any[]> {
  try {
    const client = await getInfisicalClient();
    
    // Note: This is a placeholder - actual implementation depends on Infisical API
    // You might need to use the Infisical REST API directly for audit logs
    const response = await fetch(`${INFISICAL_API_URL}/api/v1/audit-logs`, {
      headers: {
        'Authorization': `Bearer ${await client.getAccessToken()}`,
      },
      params: {
        projectId: INFISICAL_PROJECT_ID,
        secretName,
        limit,
      },
    });

    return await response.json();
  } catch (error) {
    console.error('Failed to fetch audit logs:', error);
    return [];
  }
}

// Export types for TypeScript
export interface SecretConfig {
  key: string;
  path?: string;
  required?: boolean;
  defaultValue?: string;
}

// Validate required secrets exist
export async function validateSecrets(configs: SecretConfig[]): Promise<boolean> {
  let allValid = true;

  for (const config of configs) {
    const value = await getSecret(config.key, config.path);
    
    if (!value && config.required) {
      console.error(`Required secret missing: ${config.key}`);
      allValid = false;
    } else if (!value && config.defaultValue) {
      // Set default value if secret doesn't exist
      process.env[config.key] = config.defaultValue;
    }
  }

  return allValid;
}

// Required secrets for the application
export const REQUIRED_SECRETS: SecretConfig[] = [
  { key: 'DATABASE_URL', required: true },
  { key: 'REDIS_URL', required: true },
  { key: 'NEXTAUTH_SECRET', required: true },
  { key: 'NEXTAUTH_URL', required: true },
  { key: 'AWS_ACCESS_KEY_ID', required: false },
  { key: 'AWS_SECRET_ACCESS_KEY', required: false },
  { key: 'COGNITO_CLIENT_ID', required: true },
  { key: 'COGNITO_CLIENT_SECRET', required: true },
  { key: 'COGNITO_USER_POOL_ID', required: true },
  { key: 'SMTP_HOST', required: false },
  { key: 'SMTP_PORT', required: false },
  { key: 'SMTP_USER', required: false },
  { key: 'SMTP_PASSWORD', required: false },
];