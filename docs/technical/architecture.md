# Technical Architecture

## System Overview

The Tamagui-Solito Generator is a Node.js CLI application that generates production-ready cross-platform projects through template composition and configuration-driven generation.

## Architecture Principles

### 1. Modular Design
- Core generator engine
- Pluggable feature modules
- Composable templates
- Extension points

### 2. Configuration-Driven
- JSON Schema validation
- Default configurations
- Override capabilities
- Environment awareness

### 3. Template Composition
- Base templates
- Feature overlays
- Custom modifications
- Version management

## Component Architecture

```
┌─────────────────────────────────────────────────────────┐
│                      CLI Interface                       │
│                    (Commander.js)                        │
└─────────────────┬───────────────────────────────────────┘
                  │
┌─────────────────▼───────────────────────────────────────┐
│                Configuration Manager                     │
│         (Schema Validation + Defaults)                   │
└─────────────────┬───────────────────────────────────────┘
                  │
┌─────────────────▼───────────────────────────────────────┐
│                  Generator Engine                        │
│              (Orchestration + State)                     │
└────┬────────────┬────────────┬────────────┬────────────┘
     │            │            │            │
┌────▼────┐ ┌────▼────┐ ┌────▼────┐ ┌────▼────┐
│Template │ │Feature  │ │Installer│ │Validator│
│Engine   │ │Composer │ │Manager  │ │Service  │
└─────────┘ └─────────┘ └─────────┘ └─────────┘
```

## Core Components

### CLI Interface
```typescript
interface CLICommand {
  name: string;
  description: string;
  options: CLIOption[];
  action: (options: any) => Promise<void>;
}

class CLI {
  private commands: Map<string, CLICommand>;
  
  registerCommand(command: CLICommand): void;
  parse(args: string[]): Promise<void>;
  showHelp(): void;
}
```

### Configuration Manager
```typescript
interface ConfigManager {
  loadConfig(path?: string): Promise<ProjectConfig>;
  validateConfig(config: ProjectConfig): ValidationResult;
  mergeWithDefaults(config: Partial<ProjectConfig>): ProjectConfig;
  promptForMissing(config: Partial<ProjectConfig>): Promise<ProjectConfig>;
}
```

### Generator Engine
```typescript
class GeneratorEngine {
  private config: ProjectConfig;
  private templateEngine: TemplateEngine;
  private featureComposer: FeatureComposer;
  
  async generate(): Promise<GenerationResult> {
    // 1. Validate configuration
    // 2. Prepare workspace
    // 3. Copy base template
    // 4. Apply features
    // 5. Process templates
    // 6. Install dependencies
    // 7. Run post-install scripts
    // 8. Validate output
  }
}
```

### Template Engine
```typescript
interface TemplateEngine {
  loadTemplate(name: string): Template;
  processTemplate(template: Template, context: any): ProcessedTemplate;
  writeTemplate(processed: ProcessedTemplate, destination: string): void;
  registerHelper(name: string, helper: Function): void;
}
```

## Data Flow

### Generation Pipeline

```
User Input → Config Validation → Template Selection → 
Feature Composition → File Generation → Dependency Installation → 
Post-Processing → Validation → Success Report
```

### Template Processing

1. **Load Base Template**: Copy core files
2. **Apply Features**: Overlay feature-specific files
3. **Process Variables**: Replace placeholders
4. **Merge Configurations**: Combine package.json, etc.
5. **Write Files**: Create project structure

## File Structure

### Generator Structure
```
tamagui-solito-generator/
├── src/
│   ├── cli.ts                 # CLI entry point
│   ├── generator.ts           # Main generator
│   ├── config/
│   │   ├── manager.ts         # Config management
│   │   ├── schema.ts          # JSON schemas
│   │   └── defaults.ts        # Default values
│   ├── templates/
│   │   ├── engine.ts          # Template engine
│   │   ├── loader.ts          # Template loader
│   │   └── processor.ts       # Variable processor
│   ├── features/
│   │   ├── composer.ts        # Feature composition
│   │   ├── registry.ts        # Feature registry
│   │   └── modules/           # Feature implementations
│   ├── installers/
│   │   ├── dependencies.ts    # NPM installer
│   │   ├── docker.ts          # Docker setup
│   │   └── infrastructure.ts  # Cloud setup
│   └── utils/
│       ├── file-system.ts     # File operations
│       ├── prompts.ts         # User prompts
│       ├── validation.ts      # Validators
│       └── logger.ts          # Logging
```

### Generated Project Structure
```
generated-app/
├── workspace/                  # Monorepo root
│   ├── apps/
│   │   ├── next/              # Web application
│   │   └── expo/              # Mobile application
│   ├── packages/
│   │   ├── ui/                # Shared components
│   │   ├── app/               # Shared logic
│   │   └── config/            # Shared config
│   └── [build artifacts]
├── docker/                    # Container configs
├── infrastructure/            # IaC files
└── docs/                      # Documentation
```

## Template System

### Template Types

#### Base Templates
- Provide core structure
- Include essential dependencies
- Set up build configuration
- Configure development environment

#### Feature Templates
- Add specific functionality
- Modify existing files
- Include new dependencies
- Provide documentation

#### Overlay Templates
- Modify base templates
- Add configuration
- Include examples
- Provide migrations

### Template Variables

```handlebars
{{projectName}}        # Project name
{{description}}        # Project description
{{domain}}            # Domain name
{{auth.provider}}     # Auth provider
{{database.type}}     # Database type
{{deployment.type}}   # Deployment type
```

### Template Composition

```typescript
class FeatureComposer {
  compose(base: Template, features: Feature[]): ComposedTemplate {
    let result = base;
    
    for (const feature of features) {
      result = this.mergeTemplate(result, feature.template);
      result = this.mergeDependencies(result, feature.dependencies);
      result = this.mergeScripts(result, feature.scripts);
    }
    
    return result;
  }
}
```

## Dependency Management

### Dependency Resolution
```typescript
interface DependencyResolver {
  resolve(features: Feature[]): DependencySet;
  detectConflicts(deps: DependencySet): Conflict[];
  installDependencies(deps: DependencySet): Promise<void>;
}
```

### Version Management
- Use exact versions for stability
- Test compatibility matrix
- Provide upgrade path
- Document breaking changes

## Error Handling

### Error Types
```typescript
enum ErrorType {
  VALIDATION_ERROR = 'VALIDATION_ERROR',
  TEMPLATE_ERROR = 'TEMPLATE_ERROR',
  DEPENDENCY_ERROR = 'DEPENDENCY_ERROR',
  FILE_SYSTEM_ERROR = 'FILE_SYSTEM_ERROR',
  NETWORK_ERROR = 'NETWORK_ERROR',
}

class GeneratorError extends Error {
  constructor(
    public type: ErrorType,
    public message: string,
    public details?: any,
    public recovery?: string
  ) {
    super(message);
  }
}
```

### Recovery Strategies
1. **Rollback**: Revert changes on failure
2. **Retry**: Attempt operation again
3. **Skip**: Continue with warnings
4. **Manual**: Provide fix instructions

## Performance Optimization

### Caching Strategy
- Cache templates locally
- Cache dependency metadata
- Cache validation schemas
- Invalidate on version change

### Parallel Operations
- Concurrent file operations
- Parallel dependency installation
- Async template processing
- Batch API requests

## Security Considerations

### Input Validation
- Sanitize user input
- Validate file paths
- Check command injection
- Verify URLs

### Secret Management
- Never hardcode secrets
- Use environment variables
- Provide .env.example
- Document requirements

### File System Safety
- Validate target directory
- Check write permissions
- Prevent path traversal
- Clean up on failure

## Testing Strategy

### Unit Tests
- Test each component
- Mock external dependencies
- Validate edge cases
- Check error handling

### Integration Tests
- Test generation pipeline
- Verify template composition
- Check dependency installation
- Validate output structure

### End-to-End Tests
- Generate projects
- Build generated code
- Run generated tests
- Deploy to staging

## Monitoring & Analytics

### Metrics Collection
- Generation success rate
- Feature usage statistics
- Error frequency
- Performance metrics

### Error Reporting
- Capture stack traces
- Log error context
- Provide debug mode
- Support issue creation

## Extensibility

### Plugin System
```typescript
interface Plugin {
  name: string;
  version: string;
  register(generator: GeneratorEngine): void;
  templates?: Template[];
  features?: Feature[];
  commands?: CLICommand[];
}
```

### Extension Points
- Custom templates
- Feature modules
- CLI commands
- Validation rules
- Post-processors

## Future Considerations

### Scalability
- Template registry
- CDN distribution
- Parallel generation
- Cloud generation

### Intelligence
- AI configuration
- Smart defaults
- Performance optimization
- Cost estimation