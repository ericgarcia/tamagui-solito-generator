#!/usr/bin/env node

import { Command } from 'commander';
import chalk from 'chalk';
import { createProject } from './commands/create';
import { validateConfig } from './commands/validate';
import { listTemplates } from './commands/templates';
import { version } from '../package.json';

const program = new Command();

program
  .name('tamagui-solito-generator')
  .description('CLI tool for generating production-ready Tamagui + Solito projects')
  .version(version);

// Create command
program
  .command('create [project-name]')
  .description('Create a new Tamagui + Solito project')
  .option('-c, --config <path>', 'Path to configuration file')
  .option('-t, --template <name>', 'Template to use (basic|with-auth|full-cloud)', 'basic')
  .option('-d, --deployment <type>', 'Deployment type (local|docker|cloud)', 'local')
  .option('--domain <domain>', 'Domain name for cloud deployment')
  .option('-i, --interactive', 'Run in interactive mode', false)
  .option('--dry-run', 'Preview without creating files', false)
  .option('--skip-install', 'Skip dependency installation', false)
  .option('-v, --verbose', 'Verbose output', false)
  .action(async (projectName, options) => {
    try {
      await createProject(projectName, options);
    } catch (error) {
      console.error(chalk.red('Error:'), error instanceof Error ? error.message : String(error));
      process.exit(1);
    }
  });

// Validate command
program
  .command('validate [config-file]')
  .description('Validate a configuration file')
  .action(async (configFile) => {
    try {
      await validateConfig(configFile);
    } catch (error) {
      console.error(chalk.red('Error:'), error instanceof Error ? error.message : String(error));
      process.exit(1);
    }
  });

// Templates command
program
  .command('templates')
  .description('List available templates')
  .action(() => {
    listTemplates();
  });

// Parse arguments
program.parse(process.argv);

// Show help if no command provided
if (!process.argv.slice(2).length) {
  program.outputHelp();
}