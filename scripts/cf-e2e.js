// E2E: dodaje domenę tą samą ścieżką co bot (pula kont + auto-zwalnianie limitu).
require('dotenv').config({ path: '/opt/krypciokgate/banita.env' });
const path = '/opt/krypciokgate/';
const axios = require(path + 'node_modules/axios');

const KEY = process.env.CLOUDFLARE_API_KEY;
const EMAIL = process.env.CLOUDFLARE_EMAIL;
const API = 'https://api.cloudflare.com/client/v4';

function headers(acc) {
	if (acc && /^cfat_/.test(acc.key)) return { Authorization: `Bearer ${acc.key}`, 'Content-Type': 'application/json' };
	if (acc) return { 'X-Auth-Email': acc.email, 'X-Auth-Key': acc.key, 'Content-Type': 'application/json' };
	if (/^cfat_/.test(KEY)) return { Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json' };
	return { 'X-Auth-Email': EMAIL, 'X-Auth-Key': KEY, 'Content-Type': 'application/json' };
}

const acc = { email: EMAIL, key: KEY };

async function freeSlots(account, h, skip) {
	const list = await axios.get(`${API}/zones?per_page=100`, { headers: h });
	const zones = list.data.result || [];
	const cand = zones.filter((z) => ['pending', 'initializing'].includes(z.status))
		.filter((z) => z.name !== skip)
		.sort((a, b) => new Date(a.modified_on) - new Date(b.modified_on));
	console.log('stref przed:', zones.length, '| kandydaci do usuniecia:', cand.length);
	for (const z of cand.slice(0, Math.max(3, zones.length - 5))) {
		await axios.delete(`${API}/zones/${z.id}`, { headers: h });
		console.log('usunieto porzucona:', z.name, z.status);
	}
}

(async () => {
	const h = headers(acc);
	const domain = `e2e${Date.now()}.sbs`;
	const body = { name: domain };
	let url = `${API}/zones`;
	let accId = null;
	if (/^cfat_/.test(acc.key)) {
		const a = await axios.get(`${API}/accounts`, { headers: h });
		accId = a.data?.result?.[0]?.id;
		body.account = { id: accId };
		url += `?account.id=${accId}`;
	}
	let res;
	try {
		res = await axios.post(url, body, { headers: h });
	} catch (e) {
		if (e.response?.data?.errors?.[0]?.code !== 1118) throw e;
		console.log('LIMIT 1118 — zwalniam miejsce...');
		await freeSlots(acc, h, domain);
		res = await axios.post(url, body, { headers: h });
	}
	const z = res.data.result;
	console.log('DODANO:', z.name, '| NS:', (z.name_servers || []).join(', '), '| status:', z.status);
})().catch((e) => {
	console.error('BLAD:', JSON.stringify(e.response?.data?.errors || e.message));
	process.exit(1);
});
