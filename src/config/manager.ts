import fs from 'fs-extra';
import path from 'path';
import Joi from 'joi';
import { ProjectConfig } from '../types';

export class ConfigManager {
  private schema: Joi.Schema;

  constructor() {
    this.schema = Joi.object({
      projectName: Joi.string().required(),
      description: Joi.string(),
      author: Joi.string(),
      license: Joi.string(),
      domain: Joi.string(),
      deployment: Joi.object({
        type: Joi.string().valid('local', 'docker', 'cloud').required(),
        cloud: Joi.object({
          provider: Joi.string().valid('aws', 'gcp', 'azure'),
          region: Joi.string(),
          infrastructure: Joi.string(),
          instance: Joi.string(),
          useSavingsPlan: Joi.boolean(),
          useSpotInstances: Joi.boolean(),
          enableCodeServer: Joi.boolean(),
          enableTailscale: Joi.boolean(),
          enableMonitoring: Joi.boolean(),
          subdomains: Joi.object()
        }).optional()
      }).required(),
      features: Joi.object().required(),
      platforms: Joi.object().required(),
      advanced: Joi.object()
    });
  }

  async loadFromFile(filePath: string): Promise<ProjectConfig> {
    const configPath = path.resolve(filePath);
    if (!await fs.pathExists(configPath)) {
      throw new Error(`Configuration file not found: ${configPath}`);
    }
    
    const config = await fs.readJSON(configPath);
    return this.validate(config);
  }

  async loadDefaults(template: string): Promise<ProjectConfig> {
    const defaultPath = path.join(__dirname, '../../config/defaults', `${template}.json`);
    if (!await fs.pathExists(defaultPath)) {
      throw new Error(`Default template not found: ${template}`);
    }
    
    return await fs.readJSON(defaultPath);
  }

  async validate(config: any): Promise<ProjectConfig> {
    const { error, value } = this.schema.validate(config);
    if (error) {
      throw new Error(`Configuration validation failed: ${error.message}`);
    }
    return value as ProjectConfig;
  }

  async mergeWithDefaults(config: Partial<ProjectConfig>, template: string = 'basic'): Promise<ProjectConfig> {
    const defaults = await this.loadDefaults(template);
    return { ...defaults, ...config } as ProjectConfig;
  }
}