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
      instance: string;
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
      provider: 'supabase' | 'firebase' | 'custom';
      features: string[];
    };
    database?: {
      type: 'postgresql' | 'mysql' | 'sqlite' | 'mongodb';
      orm?: 'prisma' | 'drizzle' | 'typeorm' | 'none';
      redis?: boolean;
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