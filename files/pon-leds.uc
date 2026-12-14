#!/usr/bin/ucode
// SPDX-License-Identifier: GPL-2.0-only
// Stock RTL9617C PON LED spec 2, using native PON and management-session state.
'use strict';
import { readfile, writefile, glob } from 'fs';

const pon = '/sys/bus/platform/devices/4f5500000.pon/';
let patterns = {};
let wifi_bound = {};
let wifi_shared_bound = null;
let wifi_shared_off = false;
let wifi_pkts = {};

function fields(text) {
	let result = {};
	for (let token in split(trim(text), /\s+/)) {
		let pair = split(token, '=');
		if (length(pair) == 2) result[pair[0]] = pair[1];
	}
	return result;
}

function required(path) {
	let text = readfile(path);
	if (text == null) die('LED state read failed: ' + path + '\n');
	return text;
}

function put(path, value) {
	let text = '' + value + '\n';
	if (writefile(path, text) != length(text)) die('LED write failed: ' + path + '\n');
}

function pattern(name, value) {
	if (patterns[name] == value) return;
	let path = '/sys/class/leds/' + name + '/';
	put(path + 'trigger', value > 1 ? 'timer' : 'none');
	if (value > 1) {
		put(path + 'delay_on', value);
		put(path + 'delay_off', value);
	} else {
		put(path + 'brightness', value);
	}
	patterns[name] = value;
}

function live(status, now) {
	if (type(status) != 'object') return false;
	let pid = '' + status.pid;
	if (!match(pid, /^[1-9][0-9]*$/)) return false;
	let process = readfile('/proc/' + pid + '/stat');
	if (process == null) return false;
	let pos = index(process, ') ');
	if (pos < 0) return false;
	let state = split(substr(process, pos + 2), ' ');
	let updated = +status.updated_ms - (+status.updated_ms % 10);
	return state[0] != 'Z' && state[0] != 'X' && state[19] == status.process_start &&
		now >= updated && now - updated < 5000;
}

function shared_wifi_led(led) {
	let active = [];
	let next_pkts = {};
	let current = null;
	let busy = null;

	for (let path in glob('/sys/class/net/*/phy80211/device/device')) {
		let id = readfile(path);
		if (id == null) continue;
		id = trim(id);
		if (id != '0xc852' && id != '0x0192') continue;
		let iface = split(path, '/')[4];
		let net = '/sys/class/net/' + iface + '/';
		let net_type = readfile(net + 'type');
		if (net_type == null || trim(net_type) != '1') continue;
		let flags = readfile(net + 'flags');
		if (flags == null || (int(trim(flags), 16) & 1) == 0) continue;
		let carrier = readfile(net + 'carrier');
		if (carrier == null || trim(carrier) != '1') continue;
		let idx = readfile(net + 'ifindex');
		if (idx == null) continue;
		let key = iface + ':' + trim(idx);
		let rx = readfile(net + 'statistics/rx_packets');
		let tx = readfile(net + 'statistics/tx_packets');
		let pkts = (rx != null ? +trim(rx) : 0) + (tx != null ? +trim(tx) : 0);
		let delta = exists(wifi_pkts, key) && pkts > wifi_pkts[key] ?
			pkts - wifi_pkts[key] : 0;
		next_pkts[key] = pkts;
		let entry = { iface: iface, key: key, delta: delta };
		push(active, entry);
		if (key == wifi_shared_bound)
			current = entry;
		if (delta > 0 && (busy == null || delta > busy.delta))
			busy = entry;
	}
	wifi_pkts = next_pkts;

	if (length(active) == 0) {
		if (wifi_shared_bound != null || !wifi_shared_off) {
			put(led + 'trigger', 'none');
			put(led + 'brightness', 0);
			wifi_shared_bound = null;
			wifi_shared_off = true;
		}
		return;
	}

	let chosen = current;
	if (chosen == null || (chosen.delta == 0 && busy != null))
		chosen = busy != null ? busy : active[0];

	if (wifi_shared_bound == null) {
		put(led + 'trigger', 'netdev');
		put(led + 'device_name', chosen.iface);
		put(led + 'link', 1);
		put(led + 'rx', 1);
		put(led + 'tx', 1);
	} else if (wifi_shared_bound != chosen.key) {
		put(led + 'device_name', chosen.iface);
	}
	wifi_shared_bound = chosen.key;
	wifi_shared_off = false;
}

function wifi_leds() {
	let shared = '/sys/class/leds/LED_WLAN/';
	if (readfile(shared + 'max_brightness') != null) {
		shared_wifi_led(shared);
		return;
	}
	for (let path in glob('/sys/class/net/*/phy80211/device/device')) {
		let id = readfile(path);
		let name = id != null && trim(id) == '0xc852' ? 'LED_WLAN_5G' :
			id != null && trim(id) == '0x0192' ? 'LED_WLAN_2G' : null;
		let iface = split(path, '/')[4];
		let net = '/sys/class/net/' + iface + '/';
		let type = readfile(net + 'type');
		if (name == null || type == null || trim(type) != '1') continue;
		let index = readfile(net + 'ifindex');
		if (index == null || wifi_bound[name] == index) continue;
		let led = '/sys/class/leds/' + name + '/';
		// A netdev can appear while its PCI probe is still registering the LED.
		if (readfile(led + 'max_brightness') == null) continue;
		put(led + 'trigger', 'netdev');
		put(led + 'device_name', iface);
		put(led + 'link', 1);
		put(led + 'rx', 1);
		put(led + 'tx', 1);
		wifi_bound[name] = index;
	}
}

// A null entry retains the previous pattern, as the stock event handler does.
const itu_patterns = { O1: 0, O2: 250, O23: 250, O4: 250, O5: 250, O7: 0 };
const gpon_states = ['O1', 'O2', 'O3', 'O4', 'O5', 'O6', 'O7'];
const xgtc_states = ['O1', 'O23', 'O4', 'O5', 'O6', 'O7'];
let line_key, auth_key, context_key, current = 0;
pattern('LED_PON', 0);

while (true) {
	wifi_leds();
	let now = +split(required('/proc/uptime'), ' ')[0] * 1000;
	let link = fields(required(pon + 'led_state'));
	let mode = link.mode, session = link.session;
	let context = mode + ':' + session;
	if (context != context_key) {
		current = 0;
		line_key = auth_key = null;
		context_key = context;
	}
	// Original blink-rate 256 converts to 12 ticks at HZ=100 (120 ms).
	pattern('LED_LOS', link.los == '1' ? 120 : 0);
	if (index(mode, 'epon') == 0) {
		let registered = link.enabled == '1' && link.registered == '1';
		let key = mode + ':' + registered;
		if (key != line_key) {
			current = registered ? 1 : 0;
			line_key = key;
			auth_key = null;
		}
		if (registered) {
			let text = readfile('/var/run/pon-oam/llid-0.json');
			let oam = null;
			if (text != null) {
				try {
					oam = json(text);
				} catch (e) {
					oam = null;
				}
			}
			if (live(oam, now) && oam.registered && oam.discovery_stable && oam.auth_state == 'accepted') {
				current = 1;
			} else {
				current = 250;
			}
		}
	} else {
		let state = (mode == 'gpon' ? gpon_states : xgtc_states)[+link.state];
		let key = mode + ':' + link.enabled + ':' + session + ':' + state;
		if (key != line_key) {
			if (link.enabled != '1') current = 0;
			else if (itu_patterns[state] != null) current = itu_patterns[state];
			line_key = key;
			auth_key = null;
		}
		let text = readfile('/var/run/pon-omci');
		let omci = text == null ? null : fields(text);
		let omci_live = live(omci, now) && omci.session == session;
		let auth = omci_live ? +omci.auth : 0;
		let provisioned = omci_live && +omci.paths > 0 && omci.error == '0';
		key = mode + ':' + session + ':' + auth + ':' + provisioned;
		if (key != auth_key) {
			if (link.enabled == '1' && state == 'O5')
				current = (auth == 1 || (auth == 0 && provisioned)) ? 1 : auth > 1 ? 0 : 250;
			auth_key = key;
		}
	}
	pattern('LED_PON', current);
	sleep(1000);
}
