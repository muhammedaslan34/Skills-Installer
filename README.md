# AI Skills Installation Script

## Prerequisites

- Node.js installed
- npx available

## How to Run

**Windows:** Open **Git Bash** or **Windows Terminal** (not a raw PowerShell pipe), `cd` to this folder, then:

```bash
bash install-skills.sh
```

Or double‑click **`install-skills.cmd`**, or in PowerShell:

```powershell
cd F:\path\to\skills-script
& "C:\Program Files\Git\bin\bash.exe" ./install-skills.sh
```

If you see “needs an interactive terminal”, you ran the script without a real TTY (keyboard). Use Git Bash or the command above from a normal terminal window.

**Linux / macOS:**

```bash
bash install-skills.sh
```

If you get a permission error:

```bash
chmod +x install-skills.sh
./install-skills.sh
```

## Adding New Skills

Add skills to `install-skills.sh` using this format:
```bash
npx skills add <repository-url> --skill <skill-name>
```

Or for skills.sh format:
```bash
npx skills add <owner>/<repo>
```

Example:
```bash
npx skills add https://github.com/username/repo-name --skill skill-name
npx skills add obra/superpowers
```

## Skill Categories

### SEO & Content Writing
| Skill | Repository |
|-------|------------|
| seo-content-writer | https://github.com/aaron-he-zhu/seo-geo-claude-skills |
| ai-seo | https://github.com/coreyhaines31/marketingskills |

### Mobile Apps
| Skill | Repository |
|-------|------------|
| vercel-react-best-practices | https://github.com/vercel-labs/agent-skills |
| vercel-react-native-skills | https://github.com/vercel-labs/agent-skills |
| building-native-ui | https://skills.sh/expo/skills/building-native-ui |

### UI & UX Design
| Skill | Repository |
|-------|------------|
| web-design-guidelines | https://github.com/vercel-labs/agent-skills |
| frontend-design | https://github.com/anthropics/skills |
| ui-ux-pro-max | https://github.com/nextlevelbuilder/ui-ux-pro-max-skill |

### Brainstorming
| Skill | Repository |
|-------|------------|
| superpowers | obra/superpowers |

### Coding & Development
| Skill | Repository |
|-------|------------|
| *Add skills here* | *Repository URL* |

### Data & Analytics
| Skill | Repository |
|-------|------------|
| *Add skills here* | *Repository URL* |

### Writing & Documentation
| Skill | Repository |
|-------|------------|
| *Add skills here* | *Repository URL* |

### Marketing & Sales
| Skill | Repository |
|-------|------------|
| *Add skills here* | *Repository URL* |

### Productivity
| Skill | Repository |
|-------|------------|
| *Add skills here* | *Repository URL* |

## Finding Skills

1. Search GitHub for "claude skills" or "ai skills"
2. Check skill repositories for available skills
3. Browse `skills/` folders in repositories
4. Visit https://skills.sh for more skills

## Contributing

Add your favorite skills to the appropriate category above and update the script.
