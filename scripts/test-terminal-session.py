#!/usr/bin/env python3
"""Deterministic launcher tests: temporary Git worktrees + PTY + fake pi; no LLM/network."""
import fcntl
import json
import os
from pathlib import Path
import pty
import subprocess
import tempfile
import unittest

RUNNER = Path(__file__).with_name('terminal-session.sh')
REMOVED = ('REMOTE_PI_DIRECT_CONFIG', 'REMOTE_PI_DAEMON', 'PI_CODING_AGENT_SESSION_DIR',
           'PI_SESSION_ID', 'PI_SESSION_FILE', 'PI_PROVIDER', 'PI_MODEL', 'PI_REASONING_LEVEL',
           'GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_COMMON_DIR', 'GIT_CONFIG_COUNT')


class LauncherTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='mesh launcher test ')
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.repo = self.root / 'repo'
        self.wt = self.root / 'worker'
        self.sessions = self.root / 'sessions'
        self.sessions.mkdir()
        self.run = self.root / 'attempt'
        self.run.mkdir()
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.node = self.bin / 'node'
        self.node.write_text('#!/bin/sh\nexit 0\n')
        self.node.chmod(0o700)
        self.fake = self.bin / 'fake-pi'
        self.fake.write_text('''#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
keys = json.loads(os.environ['TEST_REMOVED_KEYS'])
Path(os.environ['TEST_CAPTURE']).write_text(json.dumps({
    'args': sys.argv[1:], 'cwd': os.getcwd(),
    'overrides': {k: os.environ.get(k) for k in keys},
    'kept': os.environ.get('TEST_PROVIDER_CREDENTIAL'),
    'tty': [os.isatty(0), os.isatty(1)],
}))
sys.exit(int(os.environ.get('TEST_EXIT', '0')))
''')
        self.fake.chmod(0o700)
        self.bootstrap = self.root / 'bootstrap.md'
        self.bootstrap.write_text('Test bootstrap: do not call any real provider.\n')
        env = dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1')
        for key in REMOVED:
            env.pop(key, None)
        def git(*args):
            return subprocess.run(['git', '-c', 'init.templateDir=', '-c', 'core.hooksPath=/dev/null',
                                   '-c', 'commit.gpgsign=false', '-c', 'user.name=Test',
                                   '-c', 'user.email=test@example.invalid', *args], env=env,
                                  check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        git('init', '-q', str(self.repo))
        git('-C', str(self.repo), 'commit', '-qm', 'test baseline', '--allow-empty')
        git('-C', str(self.repo), 'worktree', 'add', '-qb', 'test-worker', str(self.wt))
        config = self.wt / '.pi/remote-pi/config.json'
        config.parent.mkdir(parents=True)
        config.write_text('{"agent_name":"ticket-01","auto_start_relay":true}')
        self.capture = self.root / 'capture.json'
        self.env = dict(os.environ, TEST_CAPTURE=str(self.capture), TEST_REMOVED_KEYS=json.dumps(REMOVED),
                        TEST_PROVIDER_CREDENTIAL='fake-preserved-value')
        self.env.update({key: 'stale-parent-value' for key in REMOVED})
        self.args = [str(self.run), str(self.wt), str(self.bin), str(self.fake), 'ticket-01',
                     'mesh-ticket-01', 'test-provider', 'exact-model', 'low', str(self.sessions), str(self.bootstrap)]

    def launch(self, tty=True):
        if not tty:
            return subprocess.run(['bash', str(RUNNER), *self.args], env=self.env,
                                  stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, timeout=10).returncode
        master, slave = pty.openpty()
        try:
            with subprocess.Popen(['bash', str(RUNNER), *self.args], env=self.env,
                                  stdin=slave, stdout=slave, stderr=slave, start_new_session=True) as proc:
                try:
                    return proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()
                    raise
        finally:
            os.close(master)
            os.close(slave)

    def test_args_environment_cwd_and_terminal(self):
        # Literal argument, not code: a shell interpolation bug would create this file.
        marker = self.root / 'INJECTED'
        self.args[7] = f'model $(touch "{marker}") with spaces'
        self.assertEqual(self.launch(), 0)
        got = json.loads(self.capture.read_text())
        self.assertEqual(got['cwd'], str(self.wt))
        self.assertEqual(got['tty'], [True, True])
        self.assertTrue(all(v is None for v in got['overrides'].values()))
        self.assertEqual(got['kept'], 'fake-preserved-value')
        self.assertIn(self.args[7], got['args'])
        self.assertIn('@' + str(self.bootstrap), got['args'])
        self.assertEqual(got['args'][got['args'].index('--session-dir') + 1], str(self.sessions))
        self.assertFalse(marker.exists())
        self.assertEqual((self.run / 'exit-code').read_text().strip(), '0')
        self.assertTrue((self.run / 'pi.pid').read_text().strip().isdigit())
        self.assertTrue((self.run / 'pi.started').read_text().strip())

    def test_no_tty_rejected(self):
        self.assertEqual(self.launch(tty=False), 64)
        self.assertFalse(self.capture.exists())

    def test_missing_model_confirmation_rejected(self):
        self.args[6] = ''
        self.assertEqual(self.launch(), 64)
        self.assertFalse(self.capture.exists())

    def test_duplicate_session_rejected_without_touching_owner(self):
        with (self.sessions / 'terminal.lock').open('w') as owner:
            fcntl.flock(owner, fcntl.LOCK_EX | fcntl.LOCK_NB)
            self.assertEqual(self.launch(), 75)
            self.assertFalse(self.capture.exists())
            self.assertEqual((self.run / 'exit-code').read_text().strip(), '75')

    def test_attempt_reuse_preserves_evidence(self):
        self.env['TEST_EXIT'] = '23'
        self.assertEqual(self.launch(), 23)
        self.assertEqual(self.launch(), 73)
        self.assertEqual((self.run / 'exit-code').read_text().strip(), '23')

    def test_pi_failure_retains_exit_code(self):
        self.env['TEST_EXIT'] = '23'
        self.assertEqual(self.launch(), 23)
        self.assertEqual((self.run / 'exit-code').read_text().strip(), '23')

    def test_main_worktree_rejected(self):
        self.args[1] = str(self.repo)
        self.assertEqual(self.launch(), 64)
        self.assertFalse(self.capture.exists())


if __name__ == '__main__':
    unittest.main(verbosity=2)
