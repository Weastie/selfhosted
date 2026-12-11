// Posts output files as a single PR comment, updating it in place on reruns.
// Used from actions/github-script: see the plan and apply workflows.
const fs = require('fs');

const MAX_SECTION = 20000; // GitHub comments max out at 65536 characters
const stripAnsi = (s) => s.replace(/\x1b\[[0-9;]*m/g, '');

const ICONS = { success: '✅', failure: '❌', cancelled: '⚪', skipped: '⏭️' };
const CHANGES_ICON = '🟡';

// Reads tofu or ansible output and says whether it changed anything.
// Returns { changed: true | false | null, summary } where null means "can't tell".
function detectChanges(kind, text) {
  if (kind === 'tofu') {
    if (/No changes\./.test(text)) return { changed: false, summary: 'no changes' };
    const plan = text.match(/Plan: ([^\n]+?)\.?$/m);
    if (plan) return { changed: true, summary: plan[1] };
    const apply = text.match(/Apply complete! Resources: ([^\n]+?)\.?$/m);
    if (apply) {
      const changed = /[1-9]/.test(apply[1]);
      return { changed, summary: changed ? apply[1] : 'no changes' };
    }
    if (/Changes to Outputs:/.test(text)) return { changed: true, summary: 'output changes only' };
    return { changed: null, summary: '' };
  }
  if (kind === 'ansible') {
    const recap = [...text.matchAll(/^(\S+)\s*:\s*ok=\d+\s+changed=(\d+)/gm)];
    if (!recap.length) return { changed: null, summary: '' };
    const hosts = recap.filter((m) => Number(m[2]) > 0);
    if (!hosts.length) return { changed: false, summary: 'no changes' };
    const list = hosts.map((m) => `${m[1]}: ${m[2]}`).join(', ');
    return { changed: true, summary: `changes on ${list}` };
  }
  return { changed: null, summary: '' };
}

module.exports = async ({ github, context, prNumber, marker, title, sections, note }) => {
  const { owner, repo } = context.repo;
  const tag = `<!-- ${marker} -->`;

  let body = `${tag}\n### ${title}\n\n`;
  if (note) body += `${note}\n\n`;
  for (const section of sections) {
    const { name, file } = section;
    const outcome = section.outcome || 'skipped'; // steps that never ran report ''
    let text = fs.existsSync(file) ? stripAnsi(fs.readFileSync(file, 'utf8')).trim() : '';
    if (!text) text = '(no output)';
    if (text.length > MAX_SECTION) {
      text = '... (truncated, see the job log)\n' + text.slice(-MAX_SECTION);
    }
    const { changed, summary } = section.kind ? detectChanges(section.kind, text) : {};
    const icon = outcome === 'success' && changed ? CHANGES_ICON : (ICONS[outcome] ?? '❔');
    const label = outcome === 'success' && summary ? summary : outcome;
    // Open failed and changed sections so they're visible without a click
    const open = outcome === 'failure' || (outcome === 'success' && changed) ? ' open' : '';
    body += `<details${open}><summary>${icon} ${name}: ${label}</summary>\n\n`;
    body += '````\n' + text + '\n````\n</details>\n\n';
  }
  const runUrl = `${context.serverUrl}/${owner}/${repo}/actions/runs/${context.runId}`;
  body += `<sub>✅ no changes · ${CHANGES_ICON} changes · ❌ failed · ⏭️ skipped · `;
  // On pull_request events context.sha is GitHub's temporary merge commit, so
  // show the PR's head commit instead.
  const sha = context.payload?.pull_request?.head?.sha ?? context.sha;
  body += `[Job log](${runUrl}) · ${sha.slice(0, 7)}</sub>\n`;

  const comments = await github.paginate(github.rest.issues.listComments, {
    owner, repo, issue_number: prNumber, per_page: 100,
  });
  const existing = comments.find((c) => c.body?.includes(tag));
  if (existing) {
    await github.rest.issues.updateComment({ owner, repo, comment_id: existing.id, body });
  } else {
    await github.rest.issues.createComment({ owner, repo, issue_number: prNumber, body });
  }
};

module.exports.detectChanges = detectChanges;

// For apply workflows: the PR a push to main came from, if any.
module.exports.mergedPrFor = async ({ github, context }) => {
  const { owner, repo } = context.repo;
  const { data } = await github.rest.repos.listPullRequestsAssociatedWithCommit({
    owner, repo, commit_sha: context.sha,
  });
  return data.find((pr) => pr.merged_at)?.number;
};

// The runner is configured by github-runner.yaml, which CI never applies (it
// would restart the runner mid-job, and CI has no root on the runner). So
// when a PR touches that playbook or a role it uses, say so in the comment.
const RUNNER_PLAYBOOK = 'ansible/github-runner.yaml';

function runnerPaths() {
  const paths = [RUNNER_PLAYBOOK];
  // Roles listed under any `roles:` key of the playbook
  let inRoles = false;
  for (const line of fs.readFileSync(RUNNER_PLAYBOOK, 'utf8').split('\n')) {
    if (/^\s*roles:\s*$/.test(line)) { inRoles = true; continue; }
    const role = line.match(/^\s*-\s*(?:role:\s*)?([\w.-]+)\s*$/);
    if (inRoles && role) paths.push(`ansible/roles/${role[1]}/`);
    else if (line.trim() && !line.trim().startsWith('#')) inRoles = false;
  }
  return paths;
}

module.exports.runnerNote = async ({ github, context, prNumber }) => {
  const { owner, repo } = context.repo;
  const files = await github.paginate(github.rest.pulls.listFiles, {
    owner, repo, pull_number: prNumber, per_page: 100,
  });
  const paths = runnerPaths();
  const touched = files
    .flatMap((f) => [f.filename, f.previous_filename].filter(Boolean))
    .filter((name) => paths.some((p) => (p.endsWith('/') ? name.startsWith(p) : name === p)));
  if (!touched.length) return '';
  const list = [...new Set(touched)].map((f) => `> - \`${f}\``).join('\n');
  return [
    '> [!WARNING]',
    '> **Runner changes, not applied by CI.** After merging, run from your laptop:',
    '> `cd ansible && ansible-playbook -i hosts github-runner.yaml`',
    '>',
    list,
  ].join('\n');
};
