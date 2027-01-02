# Branches, versions and releases

The same in every game. What differs is in `game.json`. Run the commands as `node tools/game.mjs <command>`.

## Apple comes first

**Nothing goes to Apple until Steve approves that exact build.** That covers every TestFlight upload, every retry and every App Store submission. "Release" isn't that approval, and neither is an earlier yes or a message from another session.

- Ask Steve with the version and build number, and send the link to the GitHub page.
- **Public repo:** after his yes, start the TestFlight workflow. GitHub holds the upload until he taps **Approve and deploy**. Never tap it for him, in any way.
- **Private repo:** GitHub can't hold it, so Steve presses **Run workflow** himself. Never start it, even after a yes in chat.
- Steve presses Submit for the App Store.

## Two requests

Once `game.json` says `"handsOff": true`:

- **"Add X" or "Fix X"** covers the branch, commits, pushes, pull request and merge once the tests pass. "Show me X first" means wait for him before merging.
- **"Release"** covers the version, tag, builds and itch upload.

While it says `false`, ask before each commit, push, merge and upload. Only Steve decides to turn it on.

**Always stop and ask** before: anything for Apple, any other store's public release, spending money or changing prices, anything that could break players' saves, deleting builds, tags or unmerged work, rewriting history, or changing keys, app IDs, accounts or who can see a repo. Ask too if the tests can't be made to pass.

## Changes

1. Start from the latest `main` on a short branch such as `claude/fix-scroll`. A session that changes files gets its own worktree.
2. Add a line under "Unreleased" in `CHANGELOG.md` if a player would notice the change.
3. Run `test`, then open a pull request.
4. When the `test` check passes, merge with a merge commit. If GitHub doesn't enforce the check, read its result yourself. Never skip a test.
5. Delete the branch. Remove the worktree after checking nothing in it is uncommitted or worth keeping.

`main` is the only permanent branch. Demos and devices are targets in `game.json`, never branches.

**To undo a change,** press Revert on its pull request and merge the new one. Never force-push `main`.

## Releases

1. On a branch, run `version 1.4.2`. PATCH normally, MINOR for a milestone, MAJOR only if Steve says so. It also raises the store build numbers.
2. Add a test save for this version if the game keeps saves. Run the full checks. Open the pull request and merge it.
3. Tag the merge commit: `git tag -a v1.4.2 -m "Version 1.4.2"`, then push the tag.
4. Run `build`. It only builds from the tag, and keeps the result in `F:\Dev\_builds`. Open any target it says it didn't open.
5. Run `release`. It uploads to itch and logs it. `release web` sends one target.
6. Run `version 1.4.3-dev`, and merge that with the log through a pull request.
7. Tell Steve the version, what changed, where it went, and anything that failed.
8. If the game goes to Apple, ask him about TestFlight. After the upload works, run `log ios` and merge that too.

**A tag never moves and a version is never reused.** If something is wrong after tagging, fix it and take the next number. If only the Apple upload failed, ask Steve, then use "Re-run failed jobs" on the same run.

## Going back

- **itch:** `rollback 1.4.1` uploads the kept older build again. Ask first unless Steve asked for it.
- **TestFlight and the App Store** can't go back. Revert the change on `main` and release the good code as a new, higher version. Apple needs Steve's approval again.
- **A small fix when `main` has moved on:** fix it on `main` first, branch `release/1.4` from the tag, copy over only that fix, release from there, then delete the branch.
- Put a format number in every save, and leave a save the game doesn't understand untouched.

## Demos

Give a demo its own target with `"demo": true`, its own export preset with the custom feature `demo`, and its own itch channel. Use `build --demo` and `release --demo`. Ask "is this the demo?" in one file, and leave full-game content out of the demo export.

## Keeping games the same

These files are identical in every game: this one, `tools/game.mjs`, `tools/ci/`, `tools/tests/game.test.mjs` and both workflows. Change them in `F:\Dev\game-template` first, then copy them out.
