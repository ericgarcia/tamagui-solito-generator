import fs from 'fs-extra';
import path from 'path';
import chalk from 'chalk';
import { execSync } from 'child_process';
import { ProjectConfig, GeneratorOptions } from './types';

export class Generator {
  constructor(
    private config: ProjectConfig,
    private options: GeneratorOptions
  ) {}

  async generate(targetDir: string): Promise<void> {
    // Create project directory
    await fs.ensureDir(targetDir);
    
    // Copy base template
    await this.copyBaseTemplate(targetDir);
    
    // Apply features
    await this.applyFeatures(targetDir);
    
    // Process templates
    await this.processTemplates(targetDir);
    
    // Create package.json
    await this.createPackageJson(targetDir);
    
    // Create configuration files
    await this.createConfigFiles(targetDir);
  }

  private async copyBaseTemplate(targetDir: string): Promise<void> {
    const templateDir = path.join(__dirname, '../templates/base');
    
    // Create basic structure
    await fs.ensureDir(path.join(targetDir, 'workspace/apps/next'));
    await fs.ensureDir(path.join(targetDir, 'workspace/apps/expo'));
    await fs.ensureDir(path.join(targetDir, 'workspace/packages'));
    await fs.ensureDir(path.join(targetDir, 'infrastructure/terraform'));
    await fs.ensureDir(path.join(targetDir, 'docker'));
    await fs.ensureDir(path.join(targetDir, 'docs'));
    
    // Copy Docker files if they exist
    const dockerComposeSource = path.join(templateDir, 'docker/docker-compose.yml');
    if (await fs.pathExists(dockerComposeSource)) {
      await fs.copy(dockerComposeSource, path.join(targetDir, 'docker-compose.yml'));
    }
    
    // Copy Terraform files if they exist
    const terraformSource = path.join(templateDir, 'infrastructure/terraform');
    if (await fs.pathExists(terraformSource)) {
      await fs.copy(terraformSource, path.join(targetDir, 'infrastructure/terraform'));
    }
  }

  private async applyFeatures(targetDir: string): Promise<void> {
    // Apply authentication feature
    if (this.config.features.auth?.enabled) {
      await this.applyAuthFeature(targetDir);
    }
    
    // Apply database feature
    if (this.config.features.database) {
      await this.applyDatabaseFeature(targetDir);
    }
    
    // Apply secrets management
    if (this.config.features.secretsManagement) {
      await this.applySecretsFeature(targetDir);
    }
  }

  private async applyAuthFeature(targetDir: string): Promise<void> {
    // Copy auth templates based on provider
    const provider = this.config.features.auth?.provider || 'cognito';
    console.log(chalk.cyan(`  Adding ${provider} authentication...`));
  }

  private async applyDatabaseFeature(targetDir: string): Promise<void> {
    // Configure database based on type
    const dbType = this.config.features.database?.type || 'rds-postgresql';
    console.log(chalk.cyan(`  Configuring ${dbType} database...`));
  }

  private async applySecretsFeature(targetDir: string): Promise<void> {
    const provider = this.config.features.secretsManagement?.provider || 'infisical';
    console.log(chalk.cyan(`  Setting up ${provider} secrets management...`));
    
    if (provider === 'infisical') {
      const infisicalSource = path.join(__dirname, '../templates/features/secrets/infisical');
      if (await fs.pathExists(infisicalSource)) {
        await fs.copy(infisicalSource, path.join(targetDir, 'config/infisical'));
      }
    }
  }

  private async processTemplates(targetDir: string): Promise<void> {
    // Replace template variables in all files
    const files = await this.getAllFiles(targetDir);
    
    for (const file of files) {
      if (file.endsWith('.yml') || file.endsWith('.tf') || file.endsWith('.json') || file.endsWith('.ts') || file.endsWith('.tsx')) {
        let content = await fs.readFile(file, 'utf8');
        
        // Replace template variables
        content = content.replace(/{{projectName}}/g, this.config.projectName);
        content = content.replace(/{{domain}}/g, this.config.domain || 'localhost');
        content = content.replace(/{{region}}/g, this.config.deployment.cloud?.region || 'us-east-1');
        content = content.replace(/{{environment}}/g, 'prod');
        
        await fs.writeFile(file, content);
      }
    }
  }

  private async getAllFiles(dir: string): Promise<string[]> {
    const files: string[] = [];
    const items = await fs.readdir(dir);
    
    for (const item of items) {
      const fullPath = path.join(dir, item);
      const stat = await fs.stat(fullPath);
      
      if (stat.isDirectory() && !item.startsWith('.') && item !== 'node_modules') {
        files.push(...await this.getAllFiles(fullPath));
      } else if (stat.isFile()) {
        files.push(fullPath);
      }
    }
    
    return files;
  }

  private async createPackageJson(targetDir: string): Promise<void> {
    const packageJson = {
      name: this.config.projectName,
      version: '1.0.0',
      description: this.config.description || '',
      author: this.config.author || '',
      license: this.config.license || 'MIT',
      scripts: {
        dev: 'docker-compose up',
        build: 'docker build -t ' + this.config.projectName + ' .',
        deploy: 'cd infrastructure/terraform && terraform apply',
        'infisical:setup': './scripts/setup-infisical.sh'
      },
      dependencies: {},
      devDependencies: {}
    };
    
    await fs.writeJSON(path.join(targetDir, 'package.json'), packageJson, { spaces: 2 });
  }

  private async createConfigFiles(targetDir: string): Promise<void> {
    // Create .env.example
    const envExample = `# Environment Variables
NODE_ENV=development
DATABASE_URL=postgresql://user:pass@localhost:5432/${this.config.projectName}
REDIS_URL=redis://localhost:6379
NEXTAUTH_URL=http://localhost:3000
NEXTAUTH_SECRET=your-secret-here

# AWS
AWS_REGION=${this.config.deployment.cloud?.region || 'us-east-1'}
AWS_ACCESS_KEY_ID=your-key
AWS_SECRET_ACCESS_KEY=your-secret

# Cognito
COGNITO_CLIENT_ID=your-client-id
COGNITO_CLIENT_SECRET=your-client-secret
COGNITO_USER_POOL_ID=your-pool-id

# Infisical
INFISICAL_TOKEN=your-token
INFISICAL_ENVIRONMENT=development
INFISICAL_API_URL=http://localhost:8080
`;
    
    await fs.writeFile(path.join(targetDir, '.env.example'), envExample);
    
    // Create .gitignore
    const gitignore = `# Dependencies
node_modules/
.pnp
.pnp.js

# Testing
coverage/
.nyc_output

# Production
build/
dist/
.next/
out/

# Environment
.env
.env.local
.env.development.local
.env.test.local
.env.production.local

# Logs
npm-debug.log*
yarn-debug.log*
yarn-error.log*
lerna-debug.log*

# OS
.DS_Store
Thumbs.db

# IDE
.vscode/
.idea/
*.swp
*.swo

# Terraform
*.tfstate
*.tfstate.*
.terraform/
*.tfvars

# Docker
docker-compose.override.yml
`;
    
    await fs.writeFile(path.join(targetDir, '.gitignore'), gitignore);
    
    // Create README
    const readme = `# ${this.config.projectName}

${this.config.description || 'A Tamagui + Solito application'}

## Quick Start

\`\`\`bash
# Install dependencies
npm install

# Start development environment
npm run dev

# Deploy to AWS
npm run deploy
\`\`\`

## Architecture

- **Frontend**: Next.js (Web) + Expo (Mobile)
- **UI**: Tamagui + Solito
- **Authentication**: ${this.config.features.auth?.provider || 'AWS Cognito'}
- **Database**: ${this.config.features.database?.type || 'RDS PostgreSQL'}
- **Cache**: ${this.config.features.database?.cache || 'ElastiCache Redis'}
- **Secrets**: ${this.config.features.secretsManagement?.provider || 'Infisical'}
- **Deployment**: ${this.config.deployment.cloud?.infrastructure || 'ECS Fargate'}

## Services

- Main App: https://${this.config.domain || 'localhost:3000'}
- API: https://api.${this.config.domain || 'localhost:3001'}
- Secrets: https://secrets.${this.config.domain || 'localhost:8080'}
- Admin: https://admin.${this.config.domain || 'localhost:9000'}

## Documentation

See the \`docs/\` directory for detailed documentation.
`;
    
    await fs.writeFile(path.join(targetDir, 'README.md'), readme);
  }

  async installDependencies(targetDir: string): Promise<void> {
    if (this.options.skipInstall) {
      return;
    }
    
    console.log(chalk.cyan('Installing dependencies...'));
    
    try {
      execSync('npm install', {
        cwd: targetDir,
        stdio: 'inherit'
      });
    } catch (error) {
      console.error(chalk.yellow('Failed to install dependencies. You can run npm install manually.'));
    }
  }

  async initializeGit(targetDir: string): Promise<void> {
    try {
      execSync('git init', {
        cwd: targetDir,
        stdio: 'pipe'
      });
      
      execSync('git add .', {
        cwd: targetDir,
        stdio: 'pipe'
      });
      
      execSync('git commit -m "Initial commit"', {
        cwd: targetDir,
        stdio: 'pipe'
      });
    } catch (error) {
      // Git init is optional, don't fail if it doesn't work
    }
  }
}