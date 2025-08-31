import chalk from 'chalk';
import ora from 'ora';
import path from 'path';
import fs from 'fs-extra';
import inquirer from 'inquirer';
import validateNpmName from 'validate-npm-package-name';
import { ConfigManager } from '../config/manager';
import { Generator } from '../generator';
import { ProjectConfig } from '../types';

interface CreateOptions {
  config?: string;
  template?: string;
  deployment?: string;
  domain?: string;
  interactive?: boolean;
  dryRun?: boolean;
  skipInstall?: boolean;
  verbose?: boolean;
}

export async function createProject(projectName: string | undefined, options: CreateOptions) {
  const spinner = ora();
  
  try {
    // Step 1: Get project configuration
    spinner.start('Loading configuration...');
    const configManager = new ConfigManager();
    let config: ProjectConfig;
    
    if (options.config) {
      // Load from config file
      config = await configManager.loadFromFile(options.config);
    } else if (options.interactive || !projectName) {
      // Interactive mode
      spinner.stop();
      config = await promptForConfiguration(projectName);
    } else {
      // Use defaults with command line options
      config = await configManager.loadDefaults(options.template || 'basic');
      config.projectName = projectName;
      if (options.deployment) config.deployment.type = options.deployment as any;
      if (options.domain) config.domain = options.domain;
    }
    
    // Step 2: Validate configuration
    spinner.start('Validating configuration...');
    const validation = validateProjectName(config.projectName);
    if (!validation.validForNewPackages) {
      spinner.fail('Invalid project name');
      console.error(chalk.red('Errors:'), validation.errors?.join(', '));
      process.exit(1);
    }
    
    await configManager.validate(config);
    spinner.succeed('Configuration validated');
    
    // Step 3: Check target directory
    const targetDir = path.join(process.cwd(), config.projectName);
    if (fs.existsSync(targetDir)) {
      spinner.fail(`Directory ${config.projectName} already exists`);
      const { overwrite } = await inquirer.prompt([
        {
          type: 'confirm',
          name: 'overwrite',
          message: 'Directory exists. Overwrite?',
          default: false,
        },
      ]);
      
      if (!overwrite) {
        console.log(chalk.yellow('Operation cancelled'));
        process.exit(0);
      }
      
      spinner.start('Removing existing directory...');
      await fs.remove(targetDir);
      spinner.succeed('Existing directory removed');
    }
    
    // Step 4: Dry run check
    if (options.dryRun) {
      console.log(chalk.cyan('\n=== Dry Run Mode ==='));
      console.log(chalk.white('Configuration:'));
      console.log(JSON.stringify(config, null, 2));
      console.log(chalk.cyan('\nNo files were created (dry run mode)'));
      return;
    }
    
    // Step 5: Generate project
    spinner.start('Generating project structure...');
    const generator = new Generator(config, {
      verbose: options.verbose || false,
      skipInstall: options.skipInstall || false,
    });
    
    await generator.generate(targetDir);
    spinner.succeed('Project structure generated');
    
    // Step 6: Install dependencies
    if (!options.skipInstall) {
      spinner.start('Installing dependencies (this may take a few minutes)...');
      await generator.installDependencies(targetDir);
      spinner.succeed('Dependencies installed');
    }
    
    // Step 7: Initialize git
    spinner.start('Initializing git repository...');
    await generator.initializeGit(targetDir);
    spinner.succeed('Git repository initialized');
    
    // Step 8: Success message
    console.log(chalk.green.bold('\n✨ Project created successfully!'));
    console.log(chalk.white('\nNext steps:'));
    console.log(chalk.cyan(`  cd ${config.projectName}`));
    
    if (options.skipInstall) {
      console.log(chalk.cyan(`  npm install`));
    }
    
    if (config.deployment.type === 'local') {
      console.log(chalk.cyan('  npm run dev'));
      console.log(chalk.white('\nYour app will be available at:'));
      console.log(chalk.cyan('  Web: http://localhost:3000'));
      console.log(chalk.cyan('  Mobile: Scan QR code from Expo'));
    } else if (config.deployment.type === 'docker') {
      console.log(chalk.cyan('  docker-compose up -d'));
      console.log(chalk.white('\nYour app will be available at:'));
      console.log(chalk.cyan('  Web: http://localhost:3000'));
      console.log(chalk.cyan('  Portainer: http://localhost:9000'));
    } else if (config.deployment.type === 'cloud') {
      console.log(chalk.cyan('  cd infrastructure'));
      console.log(chalk.cyan('  terraform init'));
      console.log(chalk.cyan('  terraform apply'));
      console.log(chalk.white('\nYour app will be available at:'));
      console.log(chalk.cyan(`  Web: https://${config.domain}`));
      console.log(chalk.cyan(`  Code: https://code.${config.domain}`));
    }
    
    console.log(chalk.white('\nDocumentation:'));
    console.log(chalk.cyan(`  ${config.projectName}/README.md`));
    console.log(chalk.cyan(`  ${config.projectName}/docs/`));
    
  } catch (error) {
    spinner.fail('Generation failed');
    throw error;
  }
}

async function promptForConfiguration(defaultName?: string): Promise<ProjectConfig> {
  console.log(chalk.cyan('\n🚀 Welcome to Tamagui-Solito Generator!\n'));
  
  const answers = await inquirer.prompt([
    {
      type: 'input',
      name: 'projectName',
      message: 'Project name:',
      default: defaultName || 'my-tamagui-app',
      validate: (input) => {
        const validation = validateNpmName(input);
        if (validation.validForNewPackages) {
          return true;
        }
        return validation.errors?.[0] || 'Invalid project name';
      },
    },
    {
      type: 'input',
      name: 'description',
      message: 'Project description:',
      default: 'A Tamagui + Solito cross-platform application',
    },
    {
      type: 'list',
      name: 'template',
      message: 'Select a template:',
      choices: [
        { name: 'Basic - Minimal setup', value: 'basic' },
        { name: 'With Auth - Includes authentication', value: 'with-auth' },
        { name: 'Full Cloud - Complete cloud setup', value: 'full-cloud' },
      ],
      default: 'basic',
    },
    {
      type: 'list',
      name: 'deployment',
      message: 'Deployment type:',
      choices: [
        { name: 'Local - Development only', value: 'local' },
        { name: 'Docker - Container-based', value: 'docker' },
        { name: 'Cloud - AWS with full setup', value: 'cloud' },
      ],
      default: 'local',
    },
  ]);
  
  // Additional prompts for cloud deployment
  if (answers.deployment === 'cloud') {
    const cloudAnswers = await inquirer.prompt([
      {
        type: 'input',
        name: 'domain',
        message: 'Domain name (e.g., myapp.com):',
        validate: (input) => {
          if (!input) return 'Domain is required for cloud deployment';
          return true;
        },
      },
      {
        type: 'confirm',
        name: 'enableCodeServer',
        message: 'Enable VS Code in browser?',
        default: true,
      },
      {
        type: 'confirm',
        name: 'enableTailscale',
        message: 'Enable Tailscale for iOS builds?',
        default: false,
      },
    ]);
    Object.assign(answers, cloudAnswers);
  }
  
  // Additional prompts for authentication
  if (answers.template === 'with-auth' || answers.template === 'full-cloud') {
    const authAnswers = await inquirer.prompt([
      {
        type: 'list',
        name: 'authProvider',
        message: 'Authentication provider:',
        choices: [
          { name: 'Supabase - Full BaaS solution', value: 'supabase' },
          { name: 'Firebase - Google\'s platform', value: 'firebase' },
          { name: 'Custom - JWT-based', value: 'custom' },
        ],
        default: 'supabase',
      },
      {
        type: 'checkbox',
        name: 'authFeatures',
        message: 'Authentication features:',
        choices: [
          { name: 'User Registration', value: 'registration', checked: true },
          { name: 'Login/Logout', value: 'login', checked: true },
          { name: 'Password Reset', value: 'passwordReset', checked: true },
          { name: 'Social Login', value: 'socialLogin' },
          { name: 'Multi-factor Auth', value: 'mfa' },
          { name: 'Email Verification', value: 'emailVerification' },
        ],
      },
    ]);
    Object.assign(answers, authAnswers);
  }
  
  // Platform selection
  const platformAnswers = await inquirer.prompt([
    {
      type: 'checkbox',
      name: 'platforms',
      message: 'Select platforms:',
      choices: [
        { name: 'Web (Next.js)', value: 'web', checked: true },
        { name: 'iOS (Expo)', value: 'ios', checked: true },
        { name: 'Android (Expo)', value: 'android', checked: true },
      ],
      validate: (input) => {
        if (input.length === 0) {
          return 'At least one platform must be selected';
        }
        return true;
      },
    },
  ]);
  
  // Build configuration object
  const configManager = new ConfigManager();
  const baseConfig = await configManager.loadDefaults(answers.template);
  
  const config: ProjectConfig = {
    ...baseConfig,
    projectName: answers.projectName,
    description: answers.description,
    deployment: {
      ...baseConfig.deployment,
      type: answers.deployment,
    },
    platforms: {
      web: platformAnswers.platforms.includes('web'),
      ios: platformAnswers.platforms.includes('ios'),
      android: platformAnswers.platforms.includes('android'),
    },
  };
  
  if (answers.domain) {
    config.domain = answers.domain;
  }
  
  if (answers.deployment === 'cloud') {
    config.deployment.cloud = {
      provider: 'aws',
      region: 'us-east-1',
      instance: 't3.large',
      enableCodeServer: answers.enableCodeServer,
      enableTailscale: answers.enableTailscale,
      enableMonitoring: true,
    };
  }
  
  if (answers.authProvider) {
    config.features.auth = {
      enabled: true,
      provider: answers.authProvider,
      features: answers.authFeatures,
    };
  }
  
  return config;
}

function validateProjectName(name: string) {
  return validateNpmName(name);
}