import fs from 'fs-extra';
import chalk from 'chalk';
import { ConfigManager } from '../config/manager';

export async function validateConfig(configFile?: string): Promise<void> {
  try {
    if (!configFile) {
      console.error(chalk.red('Please provide a configuration file path'));
      process.exit(1);
    }
    
    const configManager = new ConfigManager();
    const config = await configManager.loadFromFile(configFile);
    
    console.log(chalk.green('✓ Configuration is valid'));
    console.log(chalk.cyan('\nConfiguration details:'));
    console.log(JSON.stringify(config, null, 2));
  } catch (error) {
    console.error(chalk.red('Configuration validation failed:'));
    console.error(error);
    process.exit(1);
  }
}