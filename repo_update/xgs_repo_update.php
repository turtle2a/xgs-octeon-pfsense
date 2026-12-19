<?php
// SPDX-License-Identifier: GPL-2.0
//
// 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
// Standalone update page for this xgs-octeon-pfsense checkout: shows the release
// indicator and license, and runs repo-update.sh (git fetch/merge --ff-only, then
// install.sh only if install-relevant files changed) on button press.

##|+PRIV
##|*IDENT=page-xgs-repo-update
##|*NAME=XGS NPU: Updates
##|*DESCR=Allow access to the XGS repo update page (pull and install git updates).
##|*MATCH=xgs_repo_update.php*
##|-PRIV

require_once("guiconfig.inc");

const XGS_PATHFILE = "/usr/local/etc/xgs_octep.path";
// The answer to the install's question, tuned or no-tune; install.sh reads it when nobody can answer.
const XGS_TUNEFILE = "/usr/local/etc/xgs_octep.tune";

function xgs_run($cmd, &$rc = null) {
	$out = array();
	exec($cmd . " 2>&1", $out, $rc);
	return trim(implode("\n", $out));
}

function xgs_repo() {
	$p = is_readable(XGS_PATHFILE) ? trim((string)file_get_contents(XGS_PATHFILE)) : "";
	if ($p === "" || !is_dir($p . "/driver")) {
		$p = "/home/xgs-octeon-pfsense";
	}
	return $p;
}

function xgs_git() {
	return is_executable("/usr/local/bin/git") ? "/usr/local/bin/git" : "git";
}

// Release indicator: nearest tag plus commits-ahead/dirty, e.g. v1.02-alpha-3-gabc1234.
function xgs_repo_version($repo) {
	if (!is_dir($repo . "/.git")) {
		return "unknown (not a git checkout)";
	}
	$v = xgs_run(xgs_git() . " -C " . escapeshellarg($repo) . " describe --tags --always --dirty 2>/dev/null");
	return $v !== "" ? $v : "unknown";
}

// Read-only "how far behind origin" from the last fetch (Check/Update refreshes it).
function xgs_repo_behind($repo) {
	if (!is_dir($repo . "/.git")) {
		return null;
	}
	$n = xgs_run(xgs_git() . " -C " . escapeshellarg($repo) . " rev-list --count 'HEAD..@{u}' 2>/dev/null");
	return ctype_digit($n) ? (int)$n : null;
}

function xgs_tune_saved() {
	$v = is_readable(XGS_TUNEFILE) ? trim((string)file_get_contents(XGS_TUNEFILE)) : "";
	return $v === "no-tune" ? "no-tune" : "tuned";
}

$repo = xgs_repo();
$output = "";
$outclass = "info";

if ($_SERVER["REQUEST_METHOD"] === "POST") {
	$action = $_POST["action"] ?? "";
	$updscript = $repo . "/repo-update.sh";
	if (!is_file($updscript)) {
		$output = sprintf(gettext("repo-update.sh not found at %s (reinstall to get this file)."), $updscript);
		$outclass = "danger";
	} elseif ($action === "check") {
		$output = xgs_run("/bin/sh " . escapeshellarg($updscript) . " --check", $rc);
		$outclass = $rc === 0 ? "info" : "danger";
	} elseif ($action === "update") {
		$output = xgs_run("/bin/sh " . escapeshellarg($updscript), $rc);
		$outclass = $rc === 0 ? "success" : "danger";
	} elseif ($action === "force") {
		$output = xgs_run("/bin/sh " . escapeshellarg($updscript) . " --force", $rc);
		$outclass = $rc === 0 ? "success" : "danger";
	} elseif ($action === "tuned" || $action === "no-tune") {
		// install.sh keeps the answer, so later updates from this page use it
		$output = xgs_run("/bin/sh " . escapeshellarg($repo . "/install.sh") . " --" . $action, $rc);
		$outclass = $rc === 0 ? "success" : "danger";
	}
}

$repo_version = xgs_repo_version($repo);
$repo_behind = xgs_repo_behind($repo);

// Pull the structured bits out of repo-update.sh's output: download speed, the list of
// files changed, and whether a reboot is recommended (driver/module files changed).
$speed_kibps = null;
if (preg_match('/speed_kibps=([0-9.]+)/', $output, $m)) {
	$speed_kibps = (float)$m[1];
}

$files_changed = array();
if (preg_match('/files changed:\n((?:  .*\n?)*)/', $output, $m)) {
	foreach (preg_split('/\n/', trim($m[1])) as $f) {
		$f = trim($f);
		if ($f !== "") {
			$files_changed[] = $f;
		}
	}
}

$reboot_recommended = null;
if (preg_match('/REBOOT_RECOMMENDED=([01])/', $output, $m)) {
	$reboot_recommended = $m[1] === "1";
}

// Bar width: 2048 KiB/s (2 MiB/s) is treated as a "full" bar, just for a visual sense of speed.
$speed_pct = $speed_kibps !== null ? (int)min(100, round($speed_kibps / 2048 * 100)) : 0;

$pgtitle = array(gettext("Status"), gettext("XGS NPU"), gettext("Updates"));
include("head.inc");
?>

<div style="text-align:right;margin-bottom:8px">
	<a class="btn btn-default btn-sm" href="xgs_lan_bridge.php"><?=gettext("LAN bridge")?></a>
	<a class="btn btn-default btn-sm" href="xgs_repo_update.php"><?=gettext("Updates")?></a>
	<a class="btn btn-default btn-sm" href="xgs_octep_status.php"><?=gettext("NPU status")?></a>
</div>

<div class="panel panel-default">
	<div class="panel-heading">
		<h2 class="panel-title">
			<?=gettext("XGS NPU Updates")?>
			<span class="label label-info pull-right" style="font-size:13px"><?=htmlspecialchars($repo_version)?></span>
		</h2>
	</div>
	<div class="panel-body table-responsive">
		<table class="table table-striped table-hover">
			<tbody>
				<tr><td><?=gettext("Release")?></td><td><code><?=htmlspecialchars($repo_version)?></code></td></tr>
				<tr><td><?=gettext("Repo checkout")?></td><td><?=htmlspecialchars($repo)?></td></tr>
				<tr><td><?=gettext("Behind origin")?></td><td><?php if ($repo_behind === null): ?><?=gettext("unknown (run Check for updates)")?><?php elseif ($repo_behind === 0): ?><span class="label label-success"><?=gettext("up to date")?></span><?php else: ?><span class="label label-warning"><?=sprintf(gettext("%d commit(s) behind"), $repo_behind)?></span><?php endif; ?></td></tr>
				<tr><td><?=gettext("License")?></td><td><?=gettext("GPL-2.0-or-later (driver/kernel sources); project code and scripts \xc2\xa9 turtle2a")?></td></tr>
			</tbody>
		</table>
		<div class="alert alert-warning"><strong><?=gettext("Back up your pfSense configuration before updating (Diagnostics > Backup & Restore). An update may change the System Tunables and the boot loader settings.")?></strong></div>
		<form method="post" action="xgs_repo_update.php">
			<button class="btn btn-default btn-sm" name="action" value="check"><?=gettext("Check for updates")?></button>
			<button class="btn btn-primary btn-sm" name="action" value="update"><?=gettext("Pull & install updates")?></button>
			<button class="btn btn-warning btn-sm" name="action" value="force" onclick="return confirm('<?=gettext("Force update: files in the project folder that were changed or added by hand are set aside (kept in the git stash, not deleted), then the published release is pulled and installed. Continue?")?>')"><?=gettext("Force update")?></button>
			<span class="help-block"><?=gettext("Pull & install: git fetch/merge --ff-only from origin, then reruns install.sh only if driver or status-page files changed in the pulled commits.")?> <?=gettext("Force update: use it when Pull & install says the update is blocked. It first sets aside the files in the project folder that differ from the published project (git stash; nothing is deleted), then pulls and installs.")?></span>
		</form>
		<form method="post" action="xgs_repo_update.php" style="margin-top:10px">
			<b><?=gettext("pfSense performance settings")?></b> <?=gettext("(boot loader lines and System Tunables)")?> &ndash; <?=gettext("now:")?> <span class="label label-<?=xgs_tune_saved() === "tuned" ? "success" : "default"?>"><?=htmlspecialchars(xgs_tune_saved())?></span><br>
			<button class="btn btn-success btn-sm" name="action" value="tuned" style="margin-top:6px"><?=gettext("Tuned (recommended)")?></button>
			<button class="btn btn-default btn-sm" name="action" value="no-tune" style="margin-top:6px" onclick="return confirm('<?=gettext("No-tune: the tuned values are taken out again and the standard pfSense values apply after a reboot. To get settings of your own back, restore your pfSense configuration backup. Continue?")?>');"><?=gettext("No-tune")?></button>
			<span class="help-block"><?=gettext("Tuned: best performance, as used for the high-load tests. No-tune: pfSense's own settings; takes the tuned values out again (reboot afterwards). An update from this page keeps the one shown. To get settings of your own back afterwards, restore your pfSense configuration backup (Diagnostics > Backup & Restore).")?></span>
		</form>
<?php if ($output !== ""): ?>
		<div class="alert alert-<?=$outclass?>" style="margin-top:10px">
			<b><?=gettext("Output")?></b>
			<pre style="margin:5px 0 0;background:none;border:0;white-space:pre-wrap"><?=htmlspecialchars($output)?></pre>
		</div>
		<div class="row" style="margin-top:10px">
<?php if ($speed_kibps !== null): ?>
			<div class="col-xs-6 col-sm-3">
				<small class="text-muted"><?=gettext("Download speed")?></small>
				<div class="progress" style="margin-bottom:5px;height:14px">
					<div class="progress-bar progress-bar-info" role="progressbar" style="width:<?=$speed_pct?>%;background-color:#337ab7"></div>
				</div>
				<small><?=htmlspecialchars(number_format($speed_kibps, 2))?> KiB/s</small>
			</div>
<?php endif; ?>
<?php if ($reboot_recommended !== null): ?>
			<div class="col-xs-6 col-sm-3">
				<small class="text-muted"><?=gettext("Reboot")?></small><br>
<?php if ($reboot_recommended): ?>
				<span class="label label-warning"><?=gettext("Recommended")?></span>
<?php else: ?>
				<span class="label label-default"><?=gettext("Not required")?></span>
<?php endif; ?>
			</div>
<?php endif; ?>
		</div>
<?php if (!empty($files_changed)): ?>
		<div class="panel panel-default" style="margin-top:10px">
			<div class="panel-heading"><?=gettext("Files changed")?> (<?=count($files_changed)?>)</div>
			<div class="panel-body" style="max-height:200px;overflow:auto">
				<ul class="list-unstyled" style="margin:0">
<?php foreach ($files_changed as $f): ?>
					<li><code><?=htmlspecialchars($f)?></code></li>
<?php endforeach; ?>
				</ul>
			</div>
		</div>
<?php endif; ?>
<?php endif; ?>
	</div>
</div>

<?php include("foot.inc"); ?>
