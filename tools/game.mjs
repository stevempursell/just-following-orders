#!/usr/bin/env node
// The same commands for every game. Settings are in game.json; the rules are in docs/standards/git-workflow.md.
// Nothing here can send a build to Apple: only the TestFlight workflow on GitHub does that, after Steve approves it.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HELP = `node tools/game.mjs <command>

  test                     run this game's checks
  version 1.4.2            set the version everywhere, and turn "Unreleased" into its changelog entry
  version 1.4.3-dev        set the next working version
  check [--tag v1.4.2]     check that the version, tag, changelog and store build number agree
  build [target ...]       build the tagged version and keep a copy (--dev: a local test build of any commit)
  release [target ...]     upload the kept builds to itch and log them
  rollback 1.4.1 [target]  upload an older kept build to itch and log it
  log ios                  log a TestFlight upload after it worked
  status                   what's where
  ios --out <folder>       make the Xcode project (GitHub runs this)

  --demo     build or release the demo targets instead of the full game
  --dry-run  for release and rollback: show what would be uploaded, and upload nothing`;

const WINDOWS_GODOT = 'C:/Users/Steve/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe';
const root = process.env.GAME_ROOT || path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const at = (...p) => path.resolve(root, ...p);
const read = (f) => fs.readFileSync(at(f), 'utf8');
const write = (f, text) => fs.writeFileSync(at(f), text);
const has = (f) => fs.existsSync(at(f));
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
class Stop extends Error {}
const stop = (why) => { throw new Stop(why); };

const game = JSON.parse(read('game.json'));
const slug = game.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const VERSION = /^\d+\.\d+\.\d+$/;

// --- running programs

function program(name) {
	if (name === 'godot') return process.env.GODOT || (process.platform === 'win32' && fs.existsSync(WINDOWS_GODOT) ? WINDOWS_GODOT : 'godot');
	if (name === 'butler') return process.env.BUTLER || 'butler';
	return name;
}

function run(command, { quiet = false, timeout, env } = {}) {
	const [name, ...args] = command;
	// npm and npx are .cmd files on Windows, and those only start through a shell
	const shell = process.platform === 'win32' && ['npm', 'npx'].includes(name);
	const r = spawnSync(program(name), args, { cwd: root, encoding: 'utf8', shell, timeout, maxBuffer: 1 << 28, env: { ...process.env, ...env } });
	const out = (r.stdout || '') + (r.stderr || '');
	if (!quiet) process.stdout.write(out);
	if (r.error && r.error.code === 'ENOENT') stop(`${name} isn't installed, or isn't where it's expected`);
	return { ok: r.status === 0 && !r.error, out, text: (r.stdout || '').trim(), why: r.error ? r.error.code : `exit code ${r.status}` };
}

const git = (...args) => run(['git', ...args], { quiet: true });
function gitOr(why, ...args) {
	const r = git(...args);
	if (!r.ok) stop(`${why}\n${r.out.trim()}`);
	return r.text;
}

// Godot can hit a script error, or fail an export, and still finish with "success".
function mustWork(command, what, options) {
	const r = run(command, options);
	if (!r.ok) stop(`${what} failed (${r.why})`);
	if (command[0] === 'godot' && /SCRIPT ERROR|Parse Error/.test(r.out)) stop(`${what} had a script error`);
}

// Games started by tests get a throwaway folder for saves and settings, so they never touch the ones Steve plays with.
function withSpareSaves(work) {
	const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-saves-`));
	try { return work({ APPDATA: dir, XDG_DATA_HOME: dir, XDG_CONFIG_HOME: dir }); } finally { fs.rmSync(dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); }
}

// --- versions

const godotFile = () => path.join(game.project, 'project.godot');
const presetsFile = () => path.join(game.project, 'export_presets.cfg');
const pbxFile = () => game.ios?.pbxproj || 'ios/App/App.xcodeproj/project.pbxproj';
const isGodot = game.engine === 'godot';
const started = () => has(isGodot ? godotFile() : 'package.json');

function projectVersion() {
	if (isGodot) return read(godotFile()).match(/^config\/version="(.*)"/m)?.[1] || '';
	return JSON.parse(read('package.json')).version || '';
}

function setProjectVersion(v) {
	if (isGodot) {
		const text = read(godotFile());
		if (/^config\/version=".*"/m.test(text)) write(godotFile(), text.replace(/^config\/version=".*"/m, `config/version="${v}"`));
		else if (/^\[application\]/m.test(text)) write(godotFile(), text.replace(/^\[application\]/m, `[application]\n\nconfig/version="${v}"`));
		else stop('project.godot has no [application] section');
		return;
	}
	for (const f of ['package.json', 'package-lock.json']) {
		if (!has(f)) continue;
		const old = read(f);
		const data = JSON.parse(old);
		data.version = v;
		if (data.packages?.['']) data.packages[''].version = v;
		write(f, JSON.stringify(data, null, old.match(/^([ \t]+)"/m)?.[1] || 2) + '\n');
	}
}

// Changes or reads one platform's settings in export_presets.cfg, leaving the other presets alone.
function preset(platform, changes = {}) {
	if (!has(presetsFile())) return null;
	const parts = read(presetsFile()).split(/^(?=\[)/m);
	const i = parts.findIndex((p) => /^\[preset\.\d+\]/.test(p) && p.includes(`\nplatform="${platform}"`));
	if (i < 0) return null;
	const o = parts.findIndex((p) => p.startsWith(parts[i].match(/^\[(preset\.\d+)\]/)[0].replace(']', '.options]')));
	if (o < 0) return null;
	for (const [key, value] of Object.entries(changes)) {
		const line = new RegExp(`^${key}=.*$`, 'm');
		if (!line.test(parts[o])) stop(`The ${platform} preset has no ${key}`);
		parts[o] = parts[o].replace(line, `${key}=${value}`);
	}
	if (Object.keys(changes).length) write(presetsFile(), parts.join(''));
	return Object.fromEntries([...parts[o].matchAll(/^([\w/]+)=(?:"(.*)"|(.*))$/gm)].map((m) => [m[1], m[2] ?? m[3]]));
}

function iosVersion() {
	if (isGodot) {
		const p = preset('iOS');
		return p && { version: p['application/short_version'], build: Number(p['application/version']) };
	}
	if (!has(pbxFile())) return null;
	const all = (key) => [...new Set([...read(pbxFile()).matchAll(new RegExp(`${key} = "?([^;"]+)"?;`, 'g'))].map((m) => m[1]))];
	const [versions, builds] = [all('MARKETING_VERSION'), all('CURRENT_PROJECT_VERSION')];
	if (versions.length !== 1 || builds.length !== 1) stop("The Xcode project's version or build number differs between its settings");
	return { version: versions[0], build: Number(builds[0]) };
}

function setIosVersion(version, build) {
	if (isGodot) return void (preset('iOS', { 'application/short_version': `"${version}"`, 'application/version': `"${build}"` }) || stop('There is no iOS preset in export_presets.cfg'));
	if (!has(pbxFile())) stop(`${pbxFile()} is missing`);
	write(pbxFile(), read(pbxFile()).replace(/MARKETING_VERSION = [^;]+;/g, `MARKETING_VERSION = ${version};`).replace(/CURRENT_PROJECT_VERSION = [^;]+;/g, `CURRENT_PROJECT_VERSION = ${build};`));
}

const LOG = 'docs/RELEASES.md';
const lastBuild = (log, store) => Math.max(0, ...[...log.matchAll(new RegExp(`${store}, build (\\d+)`, 'g'))].map((m) => Number(m[1])));
const escape = (v) => v.replace(/\./g, '\\.');
const changelogEntry = (v) => read('CHANGELOG.md').match(new RegExp(`^## \\[?v?${escape(v)}\\]?(?![\\w.-]).*$([\\s\\S]*?)(?=^## |$(?![\\s\\S]))`, 'm'))?.[1].trim();

function tagUsed(v) {
	if (git('tag', '--list', `v${v}`).text) return true;
	if (!git('remote', 'get-url', 'origin').ok) return false;
	return Boolean(gitOr("Couldn't ask GitHub which versions are used", 'ls-remote', '--tags', 'origin', `refs/tags/v${v}`));
}

function setVersion(v) {
	if (!started()) stop('There is no game in this folder yet');
	const plain = v?.replace(/-dev$/, '');
	if (!VERSION.test(plain || '')) stop('Give a version such as 1.4.2, or 1.4.3-dev');
	if (tagUsed(plain)) stop(`v${plain} was already used. Take the next number`);
	if (v !== plain) {
		setProjectVersion(v);
		return console.log(`Now working on ${v}`);
	}
	const text = read('CHANGELOG.md');
	const m = text.match(/^## Unreleased[ \t]*\r?\n([\s\S]*?)(?=^## |$(?![\s\S]))/m);
	if (!m || !m[1].trim()) stop('Nothing is listed under "## Unreleased" in CHANGELOG.md. Say what changed first');
	// Everything that can go wrong is checked above this line or here, before the changelog is touched.
	if (game.apple) setIosVersion(v, Math.max(lastBuild(read(LOG), 'iOS') + 1, iosVersion()?.build || 0));
	const android = isGodot && preset('Android');
	if (android) preset('Android', { 'version/name': `"${v}"`, 'version/code': Math.max(lastBuild(read(LOG), 'Android') + 1, Number(android['version/code']) || 0) });
	setProjectVersion(v);
	write('CHANGELOG.md', text.replace(m[0], () => `## Unreleased\n\n## ${v} - ${today()}\n\n${m[1].trim()}\n\n`).trimEnd() + '\n');
	console.log(`Version ${v}${game.apple ? `, iOS build ${iosVersion().build}` : ''}`);
}

function check({ tag, log, apple = game.apple } = {}) {
	if (!started()) stop('There is no game in this folder yet');
	const v = projectVersion();
	const wrong = [];
	if (!VERSION.test(v)) wrong.push(`The project's version is "${v}", which isn't a release version such as 1.4.2`);
	if (tag && tag !== `v${v}`) wrong.push(`The tag is ${tag}, but the project says ${v}`);
	if (VERSION.test(v) && !changelogEntry(v)) wrong.push(`CHANGELOG.md has no entry for ${v}`);
	if (apple) {
		const ios = iosVersion();
		const last = lastBuild(log ? fs.readFileSync(log, 'utf8') : read(LOG), 'iOS');
		if (!ios) wrong.push('There is no iOS project or preset');
		else {
			if (ios.version !== v) wrong.push(`The iOS version is ${ios.version}, but the project says ${v}`);
			if (!(ios.build > last)) wrong.push(`iOS build ${ios.build} was already used. It has to be above ${last}`);
		}
	}
	if (wrong.length) stop(wrong.join('\n'));
	console.log(`${v} is consistent${apple ? `, iOS build ${iosVersion().build}` : ''}`);
	return v;
}

// --- tests

function test() {
	if (!started()) return console.log('No game here yet, so there is nothing to test.');
	if (!game.test?.length) stop('game.json lists no tests');
	for (const command of game.test) {
		console.log(`\n> ${command.join(' ')}`);
		if (command[0] === 'godot') withSpareSaves((env) => mustWork(command, command.join(' '), { env }));
		else mustWork(command, command.join(' '));
	}
	console.log('\nALL PASSED');
}

// --- builds

const buildFolder = (v) => path.join(game.builds, slug, v);

function targets(names, demo) {
	const all = Object.entries(game.targets).filter(([, t]) => Boolean(t.demo) === Boolean(demo));
	for (const n of names) if (!all.some(([k]) => k === n)) stop(`There is no ${demo ? 'demo ' : ''}target called ${n}. There are: ${all.map(([k]) => k).join(', ') || 'none'}`);
	const picked = all.filter(([k]) => !names.length || names.includes(k));
	if (!picked.length) stop(`game.json has no ${demo ? 'demo ' : ''}targets`);
	return picked;
}

const listFiles = (dir) => fs.readdirSync(dir, { recursive: true, withFileTypes: true }).filter((e) => e.isFile()).map((e) => path.join(e.parentPath, e.name));

function build(names, { dev, demo }) {
	const list = targets(names, demo);
	let v = projectVersion();
	const commit = gitOr('This is not a git repo', 'rev-parse', '--short', 'HEAD');
	if (dev) v = 'dev';
	else {
		// The store build number isn't checked: an itch build may be made again after its TestFlight upload was logged.
		check({ tag: `v${v}`, apple: false });
		const tagged = git('rev-parse', '--verify', `refs/tags/v${v}^{commit}`);
		if (!tagged.ok) stop(`v${v} isn't tagged yet. Builds are made from the tag`);
		if (tagged.text !== gitOr('', 'rev-parse', 'HEAD')) stop(`This folder isn't on v${v}. Check it out first: git checkout --detach v${v}`);
		const dirty = gitOr('', 'status', '--porcelain');
		if (dirty) stop(`This folder has changes that aren't in v${v}:\n${dirty}`);
	}
	for (const [name] of list) {
		if (!dev && fs.existsSync(path.join(buildFolder(v), `${name}.json`))) stop(`${name} ${v} is already built and kept in ${buildFolder(v)}. Kept builds are never replaced`);
	}
	if (isGodot) mustWork(['godot', '--headless', '--path', game.project, '--import'], 'Importing');
	for (const [name, t] of list) {
		const out = path.join(buildFolder(v), name);
		fs.rmSync(out, { recursive: true, force: true });
		fs.mkdirSync(out, { recursive: true });
		console.log(`\n> building ${name} ${v}`);
		if (t.command) {
			fs.rmSync(at(t.from), { recursive: true, force: true });
			mustWork(t.command, `Building ${name}`);
			if (!fs.existsSync(at(t.from))) stop(`Building ${name} made no ${t.from} folder`);
			fs.cpSync(at(t.from), out, { recursive: true });
		} else {
			mustWork(['godot', '--headless', '--path', game.project, '--export-release', t.preset, path.join(out, t.file)], `Exporting ${name}`);
		}
		const main = path.join(out, t.file);
		if (!fs.existsSync(main) || !fs.statSync(main).size) stop(`Building ${name} finished, but ${t.file} is missing or empty`);
		if (isGodot && !listFiles(out).some((f) => f.endsWith('.pck')) && !t.embedded) stop(`${name} has no .pck file, so the game isn't in it. If the preset embeds it, set "embedded": true`);
		let opened = false;
		if (t.start && process.platform === 'win32') {
			const r = withSpareSaves((env) => spawnSync(main, ['--headless', '--quit-after', '120'], { cwd: out, encoding: 'utf8', timeout: 60000, env: { ...process.env, ...env } }));
			if (r.status !== 0 || /SCRIPT ERROR/.test(r.stdout + r.stderr)) stop(`${name} was built but doesn't start properly:\n${r.stdout}${r.stderr}`);
			opened = true;
		}
		const size = listFiles(out).reduce((sum, f) => sum + fs.statSync(f).size, 0);
		fs.writeFileSync(path.join(buildFolder(v), `${name}.json`), JSON.stringify({ game: game.name, version: v, target: name, commit, built: today(), opened, bytes: size }, null, '\t') + '\n');
		console.log(`${name}: ${(size / 1048576).toFixed(1)} MB, ${opened ? 'starts' : 'NOT opened, so open it by hand'}`);
	}
	console.log(`\nKept in ${buildFolder(v)}`);
}

// --- itch

function addRows(rows) {
	const lines = read(LOG).split('\n');
	const head = lines.findIndex((l) => /^\|\s*Version\s*\|\s*Where/.test(l));
	if (head < 0) stop(`${LOG} has no "| Version | Where" table`);
	let end = head;
	while (lines[end + 1]?.startsWith('|')) end++;
	lines.splice(end + 1, 0, ...rows.map((r) => `| ${r.join(' | ')} |`));
	write(LOG, lines.join('\n'));
}

function upload(v, names, { demo, dry, note = '' }) {
	if (!/^[\w-]+\/[\w-]+$/.test(game.itch)) stop('Set "itch" in game.json to the page, such as "knottheory/my-game"');
	const list = targets(names, demo).filter(([, t]) => t.channel);
	if (!list.length) stop('None of those targets has an itch channel');
	const tag = gitOr("Couldn't check the tag on GitHub", 'ls-remote', '--tags', 'origin', `refs/tags/v${v}`);
	if (!tag) stop(`v${v} isn't on GitHub. Push the tag before uploading`);
	const kept = list.map(([name, t]) => {
		const info = path.join(buildFolder(v), `${name}.json`);
		if (!fs.existsSync(info)) stop(`There is no kept ${name} build of ${v} in ${buildFolder(v)}`);
		return [name, t, JSON.parse(fs.readFileSync(info, 'utf8'))];
	});
	if (!read(LOG).includes('| Version | Where')) stop(`${LOG} has no "| Version | Where" table`);
	for (const [name, t, info] of kept) {
		const where = `${game.itch}:${t.channel}`;
		const label = demo ? `${v}-demo` : v;
		if (dry) { console.log(`Would upload ${name} ${label} to ${where}`); continue; }
		const r = run(['butler', 'push', path.join(buildFolder(v), name), where, '--userversion', label]);
		if (!r.ok) stop(`The ${name} upload failed. Anything before it in this list did go up, and is in ${LOG}`);
		addRows([[label, `itch, ${t.channel}`, info.commit, today(), note]]);
		console.log(`${name} ${label} is on ${where}`);
	}
}

function release(names, options) {
	const v = projectVersion();
	if (!VERSION.test(v)) stop(`The project says ${v}. Check out the release tag first`);
	upload(v, names, options);
	if (game.apple && !options.demo) console.log(`\nApple: nothing was sent. Ask Steve to approve ${v}, iOS build ${iosVersion()?.build}, for TestFlight.`);
}

function logIos() {
	const ios = iosVersion();
	if (!game.apple || !ios) stop("This game doesn't go to Apple");
	const tag = git('rev-parse', '--short', `refs/tags/v${ios.version}^{commit}`);
	if (!tag.ok) stop(`v${ios.version} isn't tagged`);
	if (ios.build <= lastBuild(read(LOG), 'iOS')) stop(`iOS build ${ios.build} is already in the log`);
	addRows([[ios.version, `iOS, build ${ios.build}`, tag.text, today(), 'TestFlight']]);
	console.log(`Logged ${ios.version}, iOS build ${ios.build}`);
}

// --- what's where

function status() {
	console.log(`${game.name}: ${started() ? projectVersion() : 'no game yet'}, on ${git('branch', '--show-current').text || 'a tag'}`);
	const tag = git('describe', '--tags', '--abbrev=0', '--match', 'v*');
	console.log(tag.ok ? `Last version: ${tag.text}, with ${git('rev-list', '--count', '--no-merges', `${tag.text}..HEAD`).text} changes since` : 'Last version: none tagged yet');
	const dirty = git('status', '--porcelain').text.split('\n').filter(Boolean).length;
	const local = git('rev-list', '--count', '--branches', '--not', '--remotes').text;
	console.log(`Not committed: ${dirty} files. Only on this PC: ${local} commits (as of the last fetch)`);
	const latest = new Map();
	for (const l of read(LOG).split('\n')) {
		const c = l.split('|').map((x) => x.trim());
		if (/^\d+\.\d+/.test(c[1] || '')) latest.set(c[2].replace(/, build.*/, '') + (c[1].endsWith('-demo') ? ' demo' : ''), `${c[1]} (${c[4]})`);
	}
	for (const [where, v] of latest) console.log(`${where}: ${v}`);
	if (!latest.size) console.log('Nothing has been released yet');
	const kept = path.join(game.builds, slug);
	const builds = fs.existsSync(kept) ? fs.readdirSync(kept).filter((d) => VERSION.test(d)) : [];
	console.log(`Kept builds: ${builds.join(', ') || 'none'}`);
}

// --- the Xcode project, made on GitHub's Linux machine for the TestFlight workflow

function ios(out) {
	if (!out) stop('Say where to put it: --out <folder>');
	fs.mkdirSync(out, { recursive: true });
	if (!isGodot) {
		if (!game.ios?.prepare || !game.ios?.folders) stop('game.json needs "ios": { "prepare": [commands], "folders": [folders Xcode needs] }');
		for (const c of game.ios.prepare) mustWork(c, c.join(' '));
		for (const f of game.ios.folders) fs.cpSync(at(f), path.join(out, f), { recursive: true });
		return;
	}
	const before = read(presetsFile());
	const name = game.name.replace(/[^A-Za-z0-9]/g, '');
	try {
		// Godot won't export without a team ID. The archive is unsigned, so a placeholder does; signing uses the real one.
		if (!preset('iOS')?.['application/app_store_team_id']) preset('iOS', { 'application/app_store_team_id': '"0000000000"' });
		mustWork(['godot', '--headless', '--path', game.project, '--import'], 'Importing');
		mustWork(['godot', '--headless', '--path', game.project, '--export-release', 'iOS', path.resolve(out, `${name}.xcodeproj`)], 'Exporting for iOS');
	} finally { write(presetsFile(), before); }
	if (!fs.existsSync(path.join(out, `${name}.pck`)) || !fs.existsSync(path.join(out, `${name}.xcodeproj/project.pbxproj`))) stop('The iOS export is missing files');
}

// --- start

function main([command, ...rest]) {
	const flags = {};
	const words = [];
	for (let i = 0; i < rest.length; i++) {
		if (['--tag', '--log', '--out'].includes(rest[i])) flags[rest[i].slice(2)] = rest[++i] || stop(`${rest[i - 1]} needs a value`);
		else if (['--dev', '--demo', '--dry-run'].includes(rest[i])) flags[rest[i].slice(2)] = true;
		else if (rest[i].startsWith('--')) stop(`There is no option called ${rest[i]}`);
		else words.push(rest[i]);
	}
	const options = { demo: flags.demo, dry: flags['dry-run'] };
	switch (command) {
		case 'test': return test();
		case 'version': return setVersion(words[0]);
		case 'check': return check(flags);
		case 'build': return build(words, flags);
		case 'release': return release(words, options);
		case 'rollback':
			if (!VERSION.test(words[0] || '')) stop('Say which version to go back to, such as: rollback 1.4.1');
			return upload(words[0], words.slice(1), { ...options, note: 'rolled back' });
		case 'log': return words[0] === 'ios' ? logIos() : stop('Only iOS uploads are logged by hand: log ios');
		case 'status': return status();
		case 'ios': return ios(flags.out);
		default: console.log(HELP); if (command && command !== 'help') process.exitCode = 1;
	}
}

try { main(process.argv.slice(2)); } catch (e) {
	if (!(e instanceof Stop)) throw e;
	console.error(`\nSTOPPED: ${e.message}`);
	process.exitCode = 1;
}
