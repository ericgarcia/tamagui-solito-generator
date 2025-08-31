import chalk from 'chalk';

export function listTemplates(): void {
  console.log(chalk.cyan('\nAvailable Templates:\n'));
  
  console.log(chalk.green('basic'));
  console.log('  Minimal Tamagui + Solito setup');
  console.log('  - Next.js web app');
  console.log('  - Expo mobile app');
  console.log('  - Local development environment\n');
  
  console.log(chalk.green('with-auth'));
  console.log('  Includes authentication');
  console.log('  - User registration/login');
  console.log('  - Session management');
  console.log('  - Docker deployment ready\n');
  
  console.log(chalk.green('full-cloud'));
  console.log('  Complete cloud deployment');
  console.log('  - AWS Cognito authentication');
  console.log('  - RDS PostgreSQL database');
  console.log('  - ECS Fargate deployment');
  console.log('  - Infisical secrets management');
  console.log('  - Full monitoring stack\n');
  
  console.log(chalk.yellow('Usage:'));
  console.log('  tamagui-solito-generator create my-app --template full-cloud\n');
}