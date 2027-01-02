// Tests for tools/game.mjs, run on a throwaway game with a pretend GitHub and a pretend butler. Nothing real is uploaded.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SCRIPT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../game.mjs');
const TABLE = '# Releases\n\n## Log\n\n| Version | Where | Commit | Date | Notes |\n|---|---|---|---|---|\n';
const PRESETS = `[preset.0]

name="Mac"
platform="macOS"

[preset.0.options]

application/short_version="9.9.9"
application/version="99"

[preset.1]

name="iOS"
platform="iOS"

[preset.1.options]

application/short_version="1.0.0"
application/version="1"
`;
const PBX = 'MARKETING_VERSION = 1.0;\nCURRENT_PROJECT_VERSION = 1;\nMARKETING_VERSION = 1.0;\nCURRENT_PROJECT_VERSION = 1;\n';

function make(t, { engine = 'web', settings = {} } = {}) {
	const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'game-test-'));
	t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
	const root = path.join(dir, 'game');
	fs.mkdirSync(path.join(root, 'docs'), { recursive: true });
	const put = (f, text) => { fs.mkdirSync(path.dirname(path.join(root, f)), { recursive: true }); fs.writeFileSync(path.join(root, f), text); };
	const get = (f) => fs.readFileSync(path.join(root, f), 'utf8');
	put('game.json', JSON.stringify({
		name: 'Test Game', engine, project: '.', apple: true, itch: 'someone/test-game', builds: path.join(dir, 'builds'),
		test: [['node', '-e', 'console.log("tested")']],
		targets: {
			web: { command: ['node', 'make.js'], from: 'dist', file: 'index.html', channel: 'web' },
			demo: { demo: true, command: ['node', 'make.js'], from: 'dist', file: 'index.html', channel: 'web-demo' },
		},
		...settings,
	}));
	put('make.js', "const fs=require('fs');fs.mkdirSync('dist');fs.writeFileSync('dist/index.html','game '+require('./package.json').version)");
	put('.gitignore', 'dist/\n');
	put('package.json', '{\n  "name": "g",\n  "version": "1.4.2-dev"\n}\n');
	put('project.godot', '[application]\n\nconfig/name="Test Game"\nconfig/version="1.4.2-dev"\n');
	put('export_presets.cfg', PRESETS);
	put('ios/App/App.xcodeproj/project.pbxproj', PBX);
	put('CHANGELOG.md', '# Changelog\n\n## Unreleased\n\n- A new $& hat\n\n## 1.4.1 - 2026-01-01\n\n- Old things\n');
	put('docs/RELEASES.md', TABLE + '| 1.4.1 | iOS, build 7 | abc | 2026-01-01 |  |\n');
	const git = (...a) => execFileSync('git', a, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
	git('init', '-q', '-b', 'main');
	git('config', 'user.name', 'Test'); git('config', 'user.email', 'test@example.com'); git('config', 'core.autocrlf', 'false');
	execFileSync('git', ['init', '-q', '--bare', path.join(dir, 'origin.git')]);
	git('remote', 'add', 'origin', path.join(dir, 'origin.git'));
	const commit = () => { git('add', '-A'); git('commit', '-q', '--allow-empty', '-m', 'x'); };
	commit();
	const game = (...a) => {
		const r = spawnSync(process.execPath, [SCRIPT, ...a], { encoding: 'utf8', env: { ...process.env, GAME_ROOT: root, BUTLER: process.execPath } });
		return { ok: r.status === 0, out: r.stdout + r.stderr };
	};
	// The pretend butler is node running a file called "push" in the game folder, which notes what it was asked to do.
	put('push', "const fs=require('fs');fs.appendFileSync('../pushed.txt',process.argv.slice(2).join(' ')+'\\n')");
	commit();
	const pushed = () => { try { return fs.readFileSync(path.join(dir, 'pushed.txt'), 'utf8').trim().split('\n'); } catch { return []; } };
	const tagAndPush = (v) => { commit(); git('tag', '-a', `v${v}`, '-m', v); git('push', '-q', 'origin', 'main', `v${v}`); };
	return { dir, put, get, git, commit, game, pushed, tagAndPush };
}
const works = (r) => assert.ok(r.ok, r.out);
const stops = (r, why) => { assert.ok(!r.ok, `should have stopped:\n${r.out}`); assert.match(r.out, why); };

test('version sets everything and writes the changelog entry', (t) => {
	const g = make(t);
	works(g.game('version', '1.4.2'));
	assert.match(g.get('package.json'), /"version": "1\.4\.2"/);
	assert.equal(g.get('ios/App/App.xcodeproj/project.pbxproj').match(/CURRENT_PROJECT_VERSION = 8;/g).length, 2);
	assert.match(g.get('CHANGELOG.md'), /## Unreleased\n\n## 1\.4\.2 - \d{4}-\d\d-\d\d\n\n- A new \$& hat\n\n## 1\.4\.1/);
	works(g.game('check', '--tag', 'v1.4.2'));
	works(g.game('version', '1.4.3-dev'));
	assert.match(g.get('ios/App/App.xcodeproj/project.pbxproj'), /MARKETING_VERSION = 1\.4\.2;/);
});

test('a Godot game changes only its iOS preset', (t) => {
	const g = make(t, { engine: 'godot' });
	works(g.game('version', '1.4.2'));
	assert.match(g.get('project.godot'), /config\/version="1\.4\.2"/);
	assert.match(g.get('export_presets.cfg'), /short_version="9\.9\.9"\napplication\/version="99"/);
	assert.match(g.get('export_presets.cfg'), /short_version="1\.4\.2"\napplication\/version="8"/);
});

test('version refuses a bad number, a used one, or an empty changelog', (t) => {
	const g = make(t);
	stops(g.game('version', '1.4'), /such as 1\.4\.2/);
	g.git('tag', 'v1.4.1');
	stops(g.game('version', '1.4.1'), /already used/);
	g.git('push', '-q', 'origin', 'v1.4.1'); g.git('tag', '-d', 'v1.4.1');
	stops(g.game('version', '1.4.1'), /already used/);
	g.put('CHANGELOG.md', '# Changelog\n\n## Unreleased\n');
	stops(g.game('version', '1.4.2'), /Nothing is listed/);
	assert.match(g.get('package.json'), /1\.4\.2-dev/);
});

test('check catches a wrong tag and a used build number', (t) => {
	const g = make(t);
	stops(g.game('check'), /isn't a release version/);
	works(g.game('version', '1.4.2'));
	stops(g.game('check', '--tag', 'v1.4.3'), /the project says 1\.4\.2/);
	g.put('newer.md', '| 1.4.2 | iOS, build 8 |');
	stops(g.game('check', '--log', path.join(g.dir, 'game/newer.md')), /already used/);
});

test('build only builds the tag, from a clean folder, once', (t) => {
	const g = make(t);
	stops(g.game('build'), /isn't a release version/);
	works(g.game('version', '1.4.2'));
	g.commit();
	stops(g.game('build'), /isn't tagged/);
	g.tagAndPush('1.4.2');
	g.put('stray.txt', 'x');
	stops(g.game('build'), /changes that aren't in/);
	g.commit();
	stops(g.game('build'), /isn't on v1\.4\.2/);
	g.git('checkout', '-q', '--detach', 'v1.4.2');
	works(g.game('build'));
	assert.equal(fs.readFileSync(path.join(g.dir, 'builds/test-game/1.4.2/web/index.html'), 'utf8'), 'game 1.4.2');
	stops(g.game('build'), /never replaced/);
});

test('release uploads to itch, logs it, and never sends anything to Apple', (t) => {
	const g = make(t);
	works(g.game('version', '1.4.2'));
	g.commit(); g.git('tag', 'v1.4.2');
	works(g.game('build')); works(g.game('build', '--demo'));
	stops(g.game('release'), /isn't on GitHub/);
	g.git('push', '-q', 'origin', 'v1.4.2');
	works(g.game('release', '--dry-run'));
	assert.deepEqual(g.pushed(), []);
	const r = g.game('release');
	works(r);
	assert.match(r.out, /Apple: nothing was sent.*build 8/);
	assert.equal(g.pushed().length, 1);
	assert.match(g.pushed()[0], /someone\/test-game:web --userversion 1\.4\.2$/);
	works(g.game('release', '--demo'));
	assert.match(g.pushed()[1], /test-game:web-demo --userversion 1\.4\.2-demo$/);
	assert.match(g.get('docs/RELEASES.md'), /build 7 .*\n\| 1\.4\.2 \| itch, web \| \w+ \| [\d-]+ \|  \|\n\| 1\.4\.2-demo \| itch, web-demo/);
	works(g.game('log', 'ios'));
	stops(g.game('log', 'ios'), /already in the log/);
	assert.match(g.game('status').out, /iOS: 1\.4\.2/);
});

test('rollback sends the kept older build again', (t) => {
	const g = make(t);
	works(g.game('version', '1.4.2'));
	g.tagAndPush('1.4.2');
	works(g.game('build'));
	g.put('CHANGELOG.md', g.get('CHANGELOG.md').replace('## Unreleased\n', '## Unreleased\n\n- More\n'));
	works(g.game('version', '1.4.3'));
	g.tagAndPush('1.4.3');
	stops(g.game('rollback'), /which version/);
	works(g.game('rollback', '1.4.2'));
	assert.match(g.pushed()[0], /1\.4\.2[\\/]web someone\/test-game:web --userversion 1\.4\.2$/);
	assert.match(g.get('docs/RELEASES.md'), /rolled back/);
	stops(g.game('rollback', '1.4.1'), /isn't on GitHub/);
});

test('a failing test stops, and a typo is not ignored', (t) => {
	works(make(t).game('test'));
	stops(make(t, { settings: { test: [['node', '-e', 'process.exit(3)']] } }).game('test'), /failed/);
	stops(make(t).game('release', '--dryrun'), /no option called/);
	stops(make(t).game('build', 'wbe'), /no target called wbe/);
});
