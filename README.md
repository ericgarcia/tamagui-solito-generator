# Tamagui-Solito Project Generator

A powerful CLI tool for generating production-ready Tamagui + Solito projects with built-in authentication, cloud deployment, and Docker orchestration.

## Features

- 🚀 **Instant Setup**: Generate a complete Tamagui + Solito project in seconds
- 🔐 **Authentication Ready**: AWS Cognito, Supabase, Firebase, or custom JWT
- 🐳 **Docker Deployment**: Production-ready Docker Compose configuration
- ☁️ **AWS Cloud Native**: ECS Fargate, RDS, ElastiCache, with Traefik load balancing
- 🔒 **Secrets Management**: Self-hosted Infisical for secure secrets management
- 📱 **Mobile First**: Expo for React Native with iOS/Android support
- 🌐 **Web Optimized**: Next.js for powerful web applications
- 🎨 **Tamagui UI**: Beautiful, performant universal components
- ⚡ **Traefik Load Balancer**: Automatic SSL, dynamic routing, cost-effective
- 🔄 **Progressive Scaling**: Start at \$45/month, scale as you grow
- 📚 **Vibe Methodology**: Specification-driven development built-in

## Quick Start

### Basic Usage

```bash
# Create a new project with interactive prompts
npx tamagui-solito-generator create my-app

# Use a configuration file
npx tamagui-solito-generator create my-app --config production.json

# Generate with specific deployment type
npx tamagui-solito-generator create my-app --deployment docker

# Full cloud setup with domain
npx tamagui-solito-generator create my-app --deployment cloud --domain myapp.com
```

### Installation Options

```bash
# Global installation
npm install -g tamagui-solito-generator

# Or use directly with npx (recommended)
npx tamagui-solito-generator create [project-name]
```

## Configuration

### Interactive Mode

If no configuration is provided, the CLI will guide you through setup:

1. Project name and description
2. Deployment type (local/docker/cloud)
3. Authentication setup
4. Database configuration
5. Platform selection (web/ios/android)
6. Optional features

### Configuration File

Create a `config.json` file to automate project generation:

```json
{
  "projectName": "my-awesome-app",
  "description": "A revolutionary mobile and web application",
  "domain": "myapp.com",
  
  "deployment": {
    "type": "docker",
    "cloud": {
      "provider": "aws",
      "instance": "t3.large",
      "enableTailscale": true,
      "enableCodeServer": true
    }
  },
  
  "features": {
    "auth": {
      "enabled": true,
      "provider": "supabase",
      "features": ["registration", "login", "passwordReset", "socialLogin"]
    },
    "database": {
      "type": "postgresql",
      "redis": true
    },
    "monitoring": true
  },
  
  "platforms": {
    "web": true,
    "ios": true,
    "android": true
  }
}
```

## Generated Project Structure

```
my-app/
├── workspace/                  # Tamagui + Solito monorepo
│   ├── apps/
│   │   ├── next/              # Next.js web application
│   │   └── expo/              # Expo mobile application
│   ├── packages/
│   │   ├── ui/                # Shared Tamagui components
│   │   ├── app/               # Shared app logic (Solito)
│   │   └── config/            # Shared configuration
│   └── turbo.json             # Turborepo configuration
│
├── docker/                     # Docker configurations
│   ├── docker-compose.yml     # Local development
│   ├── docker-compose.prod.yml # Production deployment
│   └── Dockerfiles/           # Service-specific Dockerfiles
│
├── infrastructure/            # Infrastructure as Code
│   ├── terraform/            # AWS infrastructure
│   └── scripts/              # Deployment scripts
│
├── docs/                      # Vibe methodology documentation
│   ├── product/
│   │   ├── product-vision.md
│   │   └── feature-requirements.md
│   └── technical/
│       ├── architecture.md
│       ├── setup-guide.md
│       └── deployment/
│
├── .env.example              # Environment variables template
├── README.md                 # Project documentation
└── package.json              # Root package configuration
```

## Deployment Options

### 1. Local Development (Default)

```bash
cd my-app
npm install
npm run dev
```

- Next.js on http://localhost:3000
- Expo on http://localhost:19000

### 2. Docker Deployment

```bash
cd my-app
docker-compose up -d
```

Includes:
- Traefik reverse proxy with SSL
- PostgreSQL database
- Redis cache
- Monitoring stack (Prometheus + Grafana)
- Portainer for container management

### 3. Cloud Development Environment

Full cloud setup with:
- EC2 instance with Docker
- Code Server (VS Code in browser)
- Tailscale network for iOS builds
- Automated SSL certificates
- Multiple subdomains

```bash
cd my-app/infrastructure
terraform init
terraform apply
```

## Template Types

### Basic Template
- Core Tamagui + Solito setup
- Navigation configured
- Basic UI components
- Development environment

### With Authentication
- User registration/login
- Password reset
- Session management
- Protected routes
- Profile management

### Full Cloud (AWS Native)
- Everything in "With Authentication"
- AWS ECS Fargate deployment
- Traefik load balancer with automatic SSL
- AWS Cognito authentication
- RDS PostgreSQL + ElastiCache Redis
- Self-hosted Infisical secrets management
- Terraform infrastructure as code
- CI/CD pipelines
- CloudWatch monitoring and logging

## CLI Commands

```bash
# Create new project
tamagui-solito-generator create [project-name] [options]

# Validate configuration
tamagui-solito-generator validate [config-file]

# List available templates
tamagui-solito-generator templates

# Update existing project
tamagui-solito-generator update [feature]

# Show version
tamagui-solito-generator --version
```

### Options

- `--config, -c` - Path to configuration file
- `--template, -t` - Template to use (basic|with-auth|full-cloud)
- `--deployment, -d` - Deployment type (local|docker|cloud)
- `--domain` - Domain name for cloud deployment
- `--interactive, -i` - Run in interactive mode
- `--dry-run` - Preview without creating files
- `--skip-install` - Skip dependency installation
- `--verbose, -v` - Verbose output

## Cost Analysis

### Deployment Costs by Phase

| Phase | Setup | Monthly Cost | Suitable For |
|-------|-------|--------------|--------------|
| Local | Free | \$0 | Development |
| Phase 1 | Single EC2 + Docker | \$45 | 0-1K users |
| Phase 2 | EC2 + RDS | \$70 | 1K-5K users |
| Phase 3 | ECS Fargate + Traefik | \$95 | 5K-10K users |
| Phase 4 | Multi-Region ECS | \$250+ | 10K-25K users |
| Phase 5 | Microservices | \$1,500+ | 25K+ users |

### AWS Cloud Stack (Phase 3+)
- **Load Balancer**: Traefik on ECS (\$15-20/month vs \$25+ for ALB)
- **Compute**: ECS Fargate tasks (pay per use)
- **Database**: RDS PostgreSQL with automated backups
- **Cache**: ElastiCache Redis for sessions
- **Auth**: AWS Cognito (10K MAU free tier)
- **Secrets**: Self-hosted Infisical
- **SSL**: Free Let's Encrypt via Traefik

## Extension Guide

### Adding Custom Templates

1. Create template in `templates/custom/`
2. Add configuration schema
3. Register in generator
4. Document usage

### Custom Features

Features are modular and can be combined:

```javascript
// generators/features/my-feature.js
module.exports = {
  name: 'my-feature',
  dependencies: ['package-1', 'package-2'],
  devDependencies: ['dev-package'],
  templates: ['templates/my-feature/**/*'],
  postInstall: async (projectPath) => {
    // Custom setup logic
  }
};
```

## Troubleshooting

### Common Issues

1. **Port conflicts**: Check if ports 3000, 19000 are in use
2. **Docker permissions**: Ensure Docker daemon is running
3. **Node version**: Requires Node.js 18+
4. **Expo CLI**: Install globally if needed

### Debug Mode

```bash
# Run with verbose logging
tamagui-solito-generator create my-app --verbose

# Dry run to preview
tamagui-solito-generator create my-app --dry-run
```

## Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

### Development Setup

```bash
# Clone the repository
git clone https://github.com/yourusername/tamagui-solito-generator
cd tamagui-solito-generator

# Install dependencies
npm install

# Link for local testing
npm link

# Run tests
npm test
```

## Support

- **Documentation**: [Full documentation](docs/)
- **Issues**: [GitHub Issues](https://github.com/yourusername/tamagui-solito-generator/issues)
- **Discord**: [Join our Discord](https://discord.gg/tamagui)

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Acknowledgments

- [Tamagui](https://tamagui.dev) - Universal UI system
- [Solito](https://solito.dev) - React Native + Next.js navigation
- [Expo](https://expo.dev) - React Native platform
- [Next.js](https://nextjs.org) - React framework

---

Built with ❤️ following the Vibe Coding Methodology