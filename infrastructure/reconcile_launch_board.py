"""Apply an explicitly reviewed checklist to the existing beta board as an operator.

Dry-run by default. Never authenticates as a user. Only untouched BASELINE_REVIEW
rows with the reviewed version are eligible; original content and prior snapshots
are preserved. This does not execute tasks or certify a production launch.
Run on the existing beta host with its protected runtime and Docker access.
"""
import argparse
import json
from pathlib import Path
import subprocess

RUNTIME = Path('/opt/myaaptha-beta/runtime')


def literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def statements(review):
    tasks = review['tasks']
    assert tasks and len({t['key'] for t in tasks}) == len(tasks), 'Duplicate/empty review'
    result = ['BEGIN;', 'SELECT id FROM launch_board_lock WHERE id=1 FOR UPDATE;']
    for task in tasks:
        assert task['status'] in {'DONE', 'READY', 'BLOCKED'}
        assert isinstance(task['expectedVersion'], int) and task['expectedVersion'] > 0
        assert task['acceptance'].strip(), 'Evidence is required'
        assert task['priority'] in {'LOW', 'NORMAL', 'HIGH', 'URGENT'}
        key = literal(task['key'])
        # Match the application's Task JSON shape so existing History UI works.
        result.append(f"""WITH eligible AS (
 SELECT * FROM launch_tasks WHERE task_key={key}
 AND status='BASELINE_REVIEW' AND version={task['expectedVersion']} FOR UPDATE
), saved AS (
 INSERT INTO launch_task_history(task_key,snapshot,changed_by)
 SELECT task_key,json_build_object('key',task_key,'moduleKey',module_key,
 'title',title,'originalIdea',original_idea,'brief',brief,'acceptance',acceptance,
 'recommendations',recommendations,'questions',questions,'status',status,
 'owner',owner_label,'priority',priority,'version',version,'updatedAt',updated_at)::text,NULL
 FROM eligible RETURNING task_key
)
UPDATE launch_tasks t SET status={literal(task['status'])},
 acceptance=COALESCE(t.acceptance,'') || E'\\n\\nOperator review {review['reviewed']}:\\n' || {literal(task['acceptance'])},
 questions={literal(task['questions'])},priority={literal(task['priority'])},
 version=t.version+1,updated_at=CURRENT_TIMESTAMP,updated_by=NULL
 FROM saved WHERE t.task_key=saved.task_key;""")
    result.extend(['COMMIT;', "SELECT json_build_object('statusCounts', (SELECT json_object_agg(status,n) FROM (SELECT status,count(*) n FROM launch_tasks GROUP BY status) s),'historyCount',(SELECT count(*) FROM launch_task_history));"])
    return '\n'.join(result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('review', type=Path)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    review = json.loads(args.review.read_text(encoding='utf-8'))
    # Validate even for dry-run; the date becomes a SQL string fragment below.
    from datetime import date
    assert date.fromisoformat(review['reviewed']).isoformat() == review['reviewed']
    sql = statements(review)
    if not args.apply:
        print(json.dumps({'apply': False, 'reviewedTasks': len(review['tasks']), 'counts': review['counts']}))
        return
    assert RUNTIME.is_dir(), 'Run only on the existing beta host'
    actual_image = subprocess.check_output(
        ['docker','inspect','--format','{{.Config.Image}}','myaaptha-beta-backend-1'],
        text=True).strip()
    assert actual_image == review['backendImage'], 'Release changed; review again before applying'
    settings = dict(line.split('=', 1) for line in (RUNTIME/'.env').read_text().splitlines()
                    if '=' in line and not line.startswith('#'))
    # Password stays inside the existing container. No tokens or user secrets read.
    cmd = ['docker','exec','-i','myaaptha-beta-postgres-1','sh','-c',
           'export PGPASSWORD="$(cat /run/secrets/postgres_password)"; exec "$@"','sh',
           'psql','--username='+settings.get('POSTGRES_USER','myaaptha'),
           '--dbname='+settings.get('POSTGRES_DB','myaaptha'),'-v','ON_ERROR_STOP=1','-At']
    completed = subprocess.run(cmd,input=sql,text=True,capture_output=True,check=True)
    # Report counts only; snapshots can contain private task descriptions.
    lines=completed.stdout.splitlines()
    updates=[line for line in lines if line.startswith('UPDATE ')]
    print(json.dumps({'updated':sum(int(line.split()[1]) for line in updates),
                      'skipped':sum(line=='UPDATE 0' for line in updates),
                      'result':json.loads(next(line for line in reversed(lines) if line.startswith('{')))}))


if __name__ == '__main__':
    main()
