export interface ProjectConfig {
  projectName: string;
  description?: string;
  author?: string;
  license?: string;
  domain?: string;
  
  deployment: {
    type: 'local' | 'docker' | 'cloud';
    cloud?: {
      provider: 'aws' | 'gcp' | 'azure';
      region: string;
      infrastructure?: 'ecs-fargate' | 'ec2-docker' | 'lambda';
      instance: string;
      useSavingsPlan?: boolean;
      useSpotInstances?: boolean;
      enableCodeServer: boolean;
      enableTailscale: boolean;
      enableMonitoring: boolean;
      subdomains?: {
        app: string;
        code: string;
        expo: string;
        admin: string;
      };
    };
  };
  
  features: {
    auth?: {
      enabled: boolean;
      provider: 'cognito' | 'supabase' | 'firebase' | 'custom';
      features: string[];
    };
    database?: {
      type: 'rds-postgresql' | 'rds-mysql' | 'dynamodb' | 'local-postgresql' | 'sqlite';
      instanceClass?: string;
      allocatedStorage?: number;
      maxAllocatedStorage?: number;
      backupRetentionDays?: number;
      orm?: 'prisma' | 'drizzle' | 'typeorm' | 'none';
      cache?: 'elasticache-redis' | 'elasticache-memcached' | 'local-redis' | 'none';
      cacheNodeType?: string;
    };
    secretsManagement?: {
      provider: 'infisical' | 'aws-secrets-manager' | 'vault' | 'none';
      selfHosted?: boolean;
      enableE2EEncryption?: boolean;
      enableAuditLogs?: boolean;
      enableVersioning?: boolean;
    };
    monitoring?: boolean;
    testing?: {
      framework: 'jest' | 'vitest' | 'none';
      e2e?: 'playwright' | 'cypress' | 'none';
    };
    ci?: {
      provider: 'github' | 'gitlab' | 'bitbucket' | 'none';
      autoDeployment?: boolean;
    };
  };
  
  platforms: {
    web: boolean;
    ios: boolean;
    android: boolean;
  };
  
  advanced?: {
    packageManager?: 'npm' | 'yarn' | 'pnpm' | 'bun';
    typescript?: boolean;
    eslint?: boolean;
    prettier?: boolean;
    husky?: boolean;
    commitlint?: boolean;
  };
}

export interface GeneratorOptions {
  verbose: boolean;
  skipInstall: boolean;
}

export interface Template {
  name: string;
  path: string;
  description: string;
  variables: Record<string, any>;
}

export interface Feature {
  name: string;
  dependencies: string[];
  devDependencies: string[];
  templates: string[];
  postInstall?: (projectPath: string) => Promise<void>;
}