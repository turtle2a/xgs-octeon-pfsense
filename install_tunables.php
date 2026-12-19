<?php
// SPDX-License-Identifier: GPL-2.0
//
// 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
//
// Used by install.sh and uninstall.sh: the pfSense System Tunables the flow offload results were
// taken with, for the host path under load from many users and streams.
//   php -f install_tunables.php [-- --dry-run]         add the ones that are not in the configuration
//   php -f install_tunables.php -- --remove [--dry-run]   take the tuned ones out again (the -- is needed)
// Adding leaves a tunable that is already in the configuration as it is. Removing takes out the
// ones this script added (they carry the description below) and any of the list that has the
// tuned value, whoever set it; one with another value stays. Exit: 0 done or nothing to do.

require_once("config.inc");
require_once("util.inc");

const XTN_MARK = "XGS performance (set by the xgs-octeon-pfsense install)";

$want = array(
	"hw.intr_storm_threshold" => "1500",
	"net.inet.ip.intr_queue_maxlen" => "3096",
	"kern.ipc.maxsockbuf" => "1100231784",
	"kern.ipc.soacceptqueue" => "1408",
	"net.inet.tcp.sendbuf_max" => "16777216",
	"net.inet.tcp.recvbuf_max" => "16777216",
	"net.inet.tcp.sendspace" => "2097152",
	"net.inet.tcp.recvspace" => "4194304",
	"net.inet.udp.recvspace" => "12848576",
	"kern.random.fortuna.minpoolsize" => "192",
	"kern.random.harvest.mask" => "292",
);

function xtn_get($path, $default = null) {
	if (function_exists("config_get_path")) {
		return config_get_path($path, $default);
	}
	global $config;
	$node = $config;
	foreach (explode("/", $path) as $k) {
		if (!is_array($node) || !array_key_exists($k, $node)) {
			return $default;
		}
		$node = $node[$k];
	}
	return $node;
}

function xtn_set($path, $value) {
	if (function_exists("config_set_path")) {
		config_set_path($path, $value);
		return;
	}
	global $config;
	$node = &$config;
	foreach (explode("/", $path) as $k) {
		if (!isset($node[$k]) || !is_array($node[$k])) {
			$node[$k] = array();
		}
		$node = &$node[$k];
	}
	$node = $value;
}

$dry = in_array("--dry-run", $argv, true);
$remove = in_array("--remove", $argv, true);

$items = xtn_get("sysctl/item", array());
if (!is_array($items)) {
	$items = array();
}
$out = array();
$changed = array();

if ($remove) {
	foreach ($items as $it) {
		$name = is_array($it) ? (string)($it["tunable"] ?? "") : "";
		if ($name !== "" && (($it["descr"] ?? "") === XTN_MARK ||
		    (isset($want[$name]) && trim((string)($it["value"] ?? "")) === $want[$name]))) {
			$changed[] = $name;
			continue;
		}
		if (isset($want[$name])) {
			echo "kept as it is (your own value): " . $name . " = " . trim((string)($it["value"] ?? "")) . "\n";
		}
		$out[] = $it;
	}
} else {
	$have = array();
	foreach ($items as $it) {
		if (is_array($it) && isset($it["tunable"])) {
			$have[(string)$it["tunable"]] = true;
		}
	}
	$out = $items;
	foreach ($want as $name => $value) {
		if (isset($have[$name])) {
			echo "kept as it is: " . $name . "\n";
			continue;
		}
		$out[] = array("tunable" => $name, "value" => $value, "descr" => XTN_MARK);
		$changed[] = $name . " = " . $value;
	}
}

if (count($changed) == 0) {
	echo ($remove ? "System Tunables: none with the tuned values to remove\n" : "System Tunables: nothing to add\n");
	exit(0);
}
foreach ($changed as $c) {
	echo ($dry ? "would " : "") . ($remove ? "remove: " : "add: ") . $c . "\n";
}
if ($dry) {
	exit(0);
}
xtn_set("sysctl/item", $out);
write_config($remove ? "XGS uninstall: performance System Tunables removed" :
    "XGS install: performance System Tunables added");
if (!function_exists("system_setup_sysctl") && file_exists("/etc/inc/system.inc")) {
	require_once("system.inc");
}
if (function_exists("system_setup_sysctl")) {
	system_setup_sysctl();
	echo ($remove ? "removed; pfSense's own values apply to all of them after a reboot\n" :
	    "applied now; see System > Advanced > System Tunables\n");
} else {
	echo "saved; they take effect at the next boot\n";
}
exit(0);
