// Posts output files as a single PR comment, updating it in place on reruns.
// Used from actions/github-script: see the plan and apply workflows.
const fs = require('fs');

const MAX_SECTION = 20000; // GitHub comments max out at 65536 characters
const stripAnsi = (s) => s.replace(/\x1b\[[0-9;]*m/g, '');

const ICONS = { success: '✅', failure: '❌', cancelled: '⚪', skipped: '⏭️' };

module.exports = async ({ github, context, prNumber, marker, title, sections }) => {
  const { owner, repo } = context.repo;
  const tag = `<!-- ${marker} -->`;

  let body = `${tag}\n### ${title}\n\n`;
  for (const section of sections) {
    const { name, file } = section;
    const outcome = section.outcome || 'skipped'; // steps that never ran report ''
    let text = fs.existsSync(file) ? stripAnsi(fs.readFileSync(file, 'utf8')).trim() : '';
    if (!text) text = '(no output)';
    if (text.length > MAX_SECTION) {
      text = '... (truncated, see the job log)\n' + text.slice(-MAX_SECTION);
    }
    const icon = ICONS[outcome] ?? '❔';
    // Open failed sections so problems are visible without a click
    const open = outcome === 'failure' ? ' open' : '';
    body += `<details${open}><summary>${icon} ${name} (${outcome})</summary>\n\n`;
    body += '````\n' + text + '\n````\n</details>\n\n';
  }
  const runUrl = `${context.serverUrl}/${owner}/${repo}/actions/runs/${context.runId}`;
  body += `<sub>[Job log](${runUrl}) · ${context.sha.slice(0, 7)}</sub>\n`;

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

// For apply workflows: the PR a push to main came from, if any.
module.exports.mergedPrFor = async ({ github, context }) => {
  const { owner, repo } = context.repo;
  const { data } = await github.rest.repos.listPullRequestsAssociatedWithCommit({
    owner, repo, commit_sha: context.sha,
  });
  return data.find((pr) => pr.merged_at)?.number;
};
