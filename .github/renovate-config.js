// Self-hosted Renovate config (run by .github/workflows/renovate.yaml).
// Each target repo's own renovate.json decides what gets updated there; this
// file only says which repos to visit.

const allRepositories = [
  'Weastie/selfhosted',
  'Weastie/soulhatch-web',
];

const target = process.env.RENOVATE_TARGET_REPO;

module.exports = {
  platform: 'github',
  repositories: target ? [target] : allRepositories,
  // Repos without a renovate.json get an onboarding PR with this config
  onboardingConfig: {
    extends: ['config:best-practices'],
    assignees: ['Weastie'],
  },
};
